;;; -*- lexical-binding: t; -*-

;;; Colors buffer text by the age of the git commit that introduced it, at
;;; word-diff granularity rather than whole-line granularity -- so rewrapping
;;; a paragraph or editing one word in a line doesn't make the rest of it
;;; look newly-written.
;;;
;;; Works by replaying the file's history oldest-to-newest: for each commit,
;;; a plain (line-granularity) diff tells us which lines are untouched
;;; context, pure insertions, or pure deletions -- all unambiguous. Only
;;; where a contiguous block of removed lines is immediately replaced by a
;;; contiguous block of added lines do we tokenize both sides and run our
;;; own word-level diff (see `age-of-text--myers-diff') to see which words
;;; (and, often, embedded newlines) actually survived vs are new. git's own
;;; `--word-diff=porcelain' was tried first and rejected: its bare `~'
;;; newline marker doesn't reliably indicate which side a newline belongs
;;; to (confirmed empirically -- a trailing newline shared between an edited
;;; old and new line can appear identical to one that's genuinely new), so
;;; it can silently misattribute age. Doing the word-level diff ourselves,
;;; only on the small replaced regions, avoids that ambiguity and is cheap.
;;;
;;; The result is self-checked against `git show HEAD:FILE' before use; a
;;; mismatch (renames, merges off the first-parent chain, binary history,
;;; a bug here, ...) is reported as an error rather than silently
;;; mis-coloring the buffer.

(require 'cl-lib)
(require 'color)

(defgroup age-of-text nil
  "Color buffer text by git-blame age, at word granularity."
  :group 'tools)

(defcustom age-of-text-new-color "#e06c75"
  "Background color for the most recently introduced text."
  :type 'color :group 'age-of-text)

(defcustom age-of-text-old-color "#3b4252"
  "Background color for the oldest text."
  :type 'color :group 'age-of-text)

(defcustom age-of-text-max-age-days 365
  "Text this old or older is clamped to `age-of-text-old-color'.
Coloring uses a log scale from 0 to this many days, so recent changes
stay visually distinguishable while old history compresses together."
  :type 'integer :group 'age-of-text)

(defcustom age-of-text-word-regexp "[[:alnum:]_]+"
  "Regexp whose matches define a `word' token when tokenizing text for the
word-level diff. Everything else (punctuation, each whitespace character
including newlines) becomes its own single-character token."
  :type 'regexp :group 'age-of-text)

;;; Tokenizing and diffing (used only within the small replaced regions of
;;; each commit's line-level diff, not on whole files)

(defun age-of-text--tokenize (text)
  "Split TEXT into a vector of token strings: maximal matches of
`age-of-text-word-regexp', plus one token per character in between."
  (let ((tokens nil) (pos 0) (len (length text)))
    (while (< pos len)
      (if (and (string-match age-of-text-word-regexp text pos)
               (= (match-beginning 0) pos))
          (progn (push (match-string 0 text) tokens)
                 (setq pos (match-end 0)))
        (push (substring text pos (1+ pos)) tokens)
        (setq pos (1+ pos))))
    (vconcat (nreverse tokens))))

(defun age-of-text--myers-trace (a b)
  "Forward pass of Myers' O(ND) diff between vectors A and B.
Return the list of per-D endpoint snapshots needed to backtrack an edit script."
  (let* ((n (length a)) (m (length b)) (max (+ n m))
         (v (make-hash-table :test 'eql)) (trace nil))
    (puthash 1 0 v)
    (catch 'found
      (dotimes (d (1+ max))
        (push (copy-hash-table v) trace)
        (let ((k (- d)))
          (while (<= k d)
            (let (x)
              (if (or (= k (- d))
                      (and (/= k d) (< (gethash (1- k) v 0) (gethash (1+ k) v 0))))
                  (setq x (gethash (1+ k) v 0))
                (setq x (1+ (gethash (1- k) v 0))))
              (let ((y (- x k)))
                (while (and (< x n) (< y m) (equal (aref a x) (aref b y)))
                  (setq x (1+ x) y (1+ y)))
                (puthash k x v)
                (when (and (>= x n) (>= y m))
                  (throw 'found nil))))
            (setq k (+ k 2))))))
    (nreverse trace)))

(defun age-of-text--myers-diff (a b)
  "Edit script from vector A to vector B: a list of (:keep AI BI) / (:del AI)
/ (:add BI), in order, covering every element of both exactly once."
  (let* ((trace (age-of-text--myers-trace a b))
         (x (length a)) (y (length b)) (d (1- (length trace))) (ops nil))
    (while (>= d 0)
      (let* ((v (nth d trace))
             (k (- x y))
             (down (or (= k (- d))
                       (and (/= k d) (< (gethash (1- k) v 0) (gethash (1+ k) v 0)))))
             (prev-k (if down (1+ k) (1- k)))
             (prev-x (gethash prev-k v 0))
             (prev-y (- prev-x prev-k)))
        (while (and (> x prev-x) (> y prev-y))
          (push (list :keep (1- x) (1- y)) ops)
          (setq x (1- x) y (1- y)))
        (when (> d 0)
          (if down (push (list :add (1- y)) ops) (push (list :del (1- x)) ops)))
        (setq x prev-x y prev-y))
      (setq d (1- d)))
    ops))

;;; Replaying history: (TEXT . AGE) run-lists and chunk bookkeeping

(defun age-of-text--push-run (acc text age)
  "Push (TEXT . AGE) onto run-list ACC, merging into the last run if its
age matches."
  (cond ((zerop (length text)) acc)
        ((and acc (= (cdr (car acc)) age))
         (setcar (car acc) (concat (caar acc) text)) acc)
        (t (cons (cons text age) acc))))

(defun age-of-text--take (chunks n)
  "Split N characters off the front of CHUNKS (list of (TEXT . AGE)).
Return (CONSUMED . REMAINING), CONSUMED a list of (TEXT . AGE)."
  (let (consumed)
    (while (> n 0)
      (unless chunks (error "age-of-text: chunk list ran short by %d chars" n))
      (let* ((chunk (car chunks)) (text (car chunk)) (age (cdr chunk)) (len (length text)))
        (if (<= len n)
            (progn (push chunk consumed) (setq n (- n len) chunks (cdr chunks)))
          (push (cons (substring text 0 n) age) consumed)
          (setq chunks (cons (cons (substring text n) age) (cdr chunks)) n 0))))
    (cons (nreverse consumed) chunks)))

(defun age-of-text--assign-ages (tokens chunks)
  "Return a vector of one age per TOKENS[i], consuming CHUNKS (a list of
(TEXT . AGE) runs whose concatenation equals the concatenation of TOKENS).
Token boundaries never straddle a chunk boundary, since chunks only ever
get coalesced (merged), never split, across calls to `age-of-text--push-run'."
  (let ((remaining chunks) (ages (make-vector (length tokens) nil)))
    (dotimes (i (length tokens))
      (let ((taken (age-of-text--take remaining (length (aref tokens i)))))
        (setq remaining (cdr taken))
        (aset ages i (cdr (car (car taken))))))
    ages))

(defun age-of-text--split-into-lines (flat-tokens)
  "Split a flat list of (TEXT . AGE) tokens into line-records (lists of
(TEXT . AGE)), cutting after every token whose text is a single newline."
  (let (lines current)
    (dolist (tok flat-tokens)
      (push tok current)
      (when (equal (car tok) "\n")
        (push (nreverse current) lines)
        (setq current nil)))
    (when current (push (nreverse current) lines))
    (nreverse lines)))

(defun age-of-text--resolve-block (del-records add-lines commit-time)
  "Resolve one replaced region of a commit's line diff.
DEL-RECORDS: old line-records (each a list of (TEXT . AGE)) being removed.
ADD-LINES: new line strings (each including its own trailing newline, if
any) replacing them. Pure insertion/deletion skips tokenizing entirely;
otherwise both sides are tokenized and word-diffed so that unchanged
words (and unchanged embedded newlines) keep their original age."
  (cond
   ((null add-lines) nil)
   ((null del-records) (mapcar (lambda (l) (list (cons l commit-time))) add-lines))
   (t
    (let* ((old-chunks (apply #'append del-records))
           (old-tokens (age-of-text--tokenize (mapconcat #'car old-chunks "")))
           (new-tokens (age-of-text--tokenize (apply #'concat add-lines)))
           (old-ages (age-of-text--assign-ages old-tokens old-chunks))
           (ops (age-of-text--myers-diff old-tokens new-tokens))
           (flat nil))
      (dolist (op ops)
        (pcase op
          (`(:keep ,oi ,ni) (push (cons (aref new-tokens ni) (aref old-ages oi)) flat))
          (`(:add ,ni) (push (cons (aref new-tokens ni) commit-time) flat))
          (`(:del ,_) nil)))
      (age-of-text--split-into-lines (nreverse flat))))))

(defun age-of-text--strip-trailing-newline (line-record)
  "Drop a trailing newline character from LINE-RECORD (a list of (TEXT . AGE)),
for the one line in a file that lacks one. No-op if it doesn't end in one."
  (when line-record
    (let* ((last (car (last line-record))) (text (car last)))
      (if (= 0 (length text))
          line-record
        (if (eq (aref text (1- (length text))) ?\n)
            (append (butlast line-record)
                    (unless (= (length text) 1)
                      (list (cons (substring text 0 -1) (cdr last)))))
          line-record)))))

(defun age-of-text--process-commit (old-lines lines start end commit-time)
  "Replay one commit's plain-diff hunk body, LINES[START,END), against
OLD-LINES (a list of line-records). Return the resulting line-records."
  (let ((old old-lines) (result nil) (del-group nil) (add-group nil))
    (cl-flet ((flush ()
                (when (or del-group add-group)
                  (setq result (nconc (nreverse (age-of-text--resolve-block
                                                  (nreverse del-group) (nreverse add-group)
                                                  commit-time))
                                       result))
                  (setq del-group nil add-group nil))))
      (cl-loop for i from start below end do
        (let* ((line (aref lines i))
               (no-nl (and (< (1+ i) end) (string-prefix-p "\\ No newline" (aref lines (1+ i))))))
          (cond
           ((string-prefix-p "\\ No newline" line) nil)
           ((string-prefix-p " " line)
            (flush)
            (push (if no-nl (age-of-text--strip-trailing-newline (car old)) (car old)) result)
            (setq old (cdr old)))
           ((string-prefix-p "-" line)
            (push (car old) del-group) (setq old (cdr old)))
           ((string-prefix-p "+" line)
            (push (concat (substring line 1) (if no-nl "" "\n")) add-group))
           (t (error "age-of-text: unexpected diff line: %S" line)))))
      (flush))
    (nconc (nreverse result) old)))

(defun age-of-text--coalesce-lines (lines)
  "Flatten LINES (list of line-records) into one coalesced (TEXT . AGE) run list."
  (let (acc)
    (dolist (line lines)
      (dolist (chunk line) (setq acc (age-of-text--push-run acc (car chunk) (cdr chunk)))))
    (nreverse acc)))

;;; Driving git and caching

(defvar age-of-text--cache (make-hash-table :test 'equal)
  "Memoized runs, keyed by (REPO-ROOT REL-PATH HEAD-SHA).")

(defconst age-of-text--marker (concat (string ?\x01) "AGE-OF-TEXT")
  "Prefix for the commit hash/timestamp line git emits before each patch.
Uses a control character so it can't collide with real file content.")

(defun age-of-text--git (dir &rest args)
  "Run git ARGS in DIR; return stdout. Signal an error on nonzero exit."
  (with-temp-buffer
    (let ((default-directory dir))
      (unless (zerop (apply #'call-process "git" nil t nil args))
        (error "age-of-text: git %s failed: %s" args (buffer-string))))
    (buffer-string)))

(defun age-of-text--compute-1 (repo-root rel)
  "Replay REL's whole first-parent history in REPO-ROOT, oldest to newest,
returning HEAD's content as (TEXT . AGE) runs.
Forces --unified=1000000 so every commit's diff for the file is exactly
one hunk spanning the whole file, which keeps the line-level replay in
`age-of-text--process-commit' free of hunk-offset bookkeeping."
  (let* ((args (list "log" "--reverse" "--first-parent" "-p" "--unified=1000000"
                      (concat "--format=" age-of-text--marker " %H %at")
                      "--" rel))
         (lines (vconcat (split-string (apply #'age-of-text--git repo-root args) "\n" t)))
         (n (length lines)) (i 0) (old-lines nil)
         (marker-re (concat "\\`" (regexp-quote age-of-text--marker) " \\([0-9a-f]+\\) \\([0-9]+\\)\\'")))
    (while (< i n)
      (if (string-match marker-re (aref lines i))
          (let ((commit-time (string-to-number (match-string 2 (aref lines i)))))
            (setq i (1+ i))
            (while (and (< i n) (not (string-prefix-p "@@ " (aref lines i))))
              (when (string-prefix-p "Binary files" (aref lines i))
                (error "age-of-text: %s has a binary diff in its history" rel))
              (setq i (1+ i)))
            (when (>= i n) (error "age-of-text: expected a hunk after commit marker"))
            (setq i (1+ i)) ; skip the "@@ ... @@" line itself
            (let ((start i))
              (while (and (< i n) (not (string-match-p marker-re (aref lines i))))
                (setq i (1+ i)))
              (setq old-lines (age-of-text--process-commit old-lines lines start i commit-time))))
        (setq i (1+ i))))
    (let* ((runs (age-of-text--coalesce-lines old-lines))
           (reconstructed (mapconcat #'car runs ""))
           (head-content (age-of-text--git repo-root "show" (concat "HEAD:" rel))))
      (unless (string= reconstructed head-content)
        (error "age-of-text: replay doesn't match HEAD for %s (got %d chars, want %d)"
               rel (length reconstructed) (length head-content)))
      runs)))

(defun age-of-text--compute (file)
  "Return HEAD's content for FILE as (TEXT . AGE) runs, AGE a unix timestamp,
cached per (repo, path, HEAD sha). Signals an error if the replay can't be
verified against HEAD."
  (let* ((repo-root (expand-file-name (or (locate-dominating-file file ".git")
                                           (error "age-of-text: %s is not in a git repository" file))))
         (rel (file-relative-name file repo-root))
         (head (string-trim (age-of-text--git repo-root "rev-parse" "HEAD")))
         (key (list repo-root rel head)))
    (or (gethash key age-of-text--cache)
        (puthash key (age-of-text--compute-1 repo-root rel) age-of-text--cache))))

;;; Coloring and overlay application

(defun age-of-text--rgb (color)
  "Return (R G B), each 0-1, for COLOR. Parses \"#rrggbb\" directly rather
than via `color-name-to-rgb', which silently misresolves hex colors when
no live display/frame is available (e.g. a non-GUI batch context)."
  (if (string-match "\\`#\\([[:xdigit:]]\\{2\\}\\)\\([[:xdigit:]]\\{2\\}\\)\\([[:xdigit:]]\\{2\\}\\)\\'" color)
      (list (/ (string-to-number (match-string 1 color) 16) 255.0)
            (/ (string-to-number (match-string 2 color) 16) 255.0)
            (/ (string-to-number (match-string 3 color) 16) 255.0))
    (color-name-to-rgb color)))

(defun age-of-text--color (age now)
  "Background color for text introduced at unix time AGE, relative to NOW."
  (let* ((age-days (max 0.0 (/ (float (- now age)) 86400)))
         (frac (min 1.0 (/ (log (1+ age-days)) (log (1+ age-of-text-max-age-days)))))
         (new (age-of-text--rgb age-of-text-new-color))
         (old (age-of-text--rgb age-of-text-old-color)))
    (apply #'color-rgb-to-hex (append (cl-mapcar (lambda (a b) (+ a (* frac (- b a)))) new old) '(2)))))

(defvar-local age-of-text--overlays nil
  "Overlays created by `age-of-text-refresh' in this buffer.")

(defun age-of-text-clear ()
  "Remove age-of-text overlays from the current buffer."
  (interactive)
  (mapc #'delete-overlay age-of-text--overlays)
  (setq age-of-text--overlays nil))

;;;###autoload
(defun age-of-text-refresh ()
  "Color the current buffer by the age of the commit that introduced each
word-level run of text (see commentary at the top of age-of-text.el).
Requires a saved, uncommitted-change-free buffer, since ages are computed
against HEAD."
  (interactive)
  (unless buffer-file-name
    (user-error "age-of-text: buffer is not visiting a file"))
  (when (buffer-modified-p)
    (user-error "age-of-text: save first -- coloring is computed against the file on disk"))
  (let* ((file (expand-file-name buffer-file-name))
         (repo-root (locate-dominating-file file ".git")))
    (unless repo-root (user-error "age-of-text: not in a git repository"))
    (setq repo-root (expand-file-name repo-root))
    (let ((rel (file-relative-name file repo-root)))
      (unless (zerop (call-process "git" nil nil nil "-C" repo-root "diff" "--quiet" "--" rel))
        (user-error "age-of-text: %s has uncommitted changes; commit or stash first" rel)))
    (age-of-text-clear)
    (message "age-of-text: computing word-level blame for %s..." (file-name-nondirectory file))
    (let* ((runs (age-of-text--compute file))
           (now (float-time))
           (pos (point-min))
           (run-length (apply #'+ (mapcar (lambda (r) (length (car r))) runs)))
           (buffer-length (- (point-max) (point-min))))
      (unless (= run-length buffer-length)
        (user-error "age-of-text: replay length (%d) doesn't match buffer length (%d) -- \
possible coding-system/line-ending mismatch between git and the buffer" run-length buffer-length))
      (dolist (run runs)
        (let* ((len (length (car run))) (end (+ pos len)))
          (when (> len 0)
            (let ((ov (make-overlay pos end)))
              (overlay-put ov 'face (list :background (age-of-text--color (cdr run) now)))
              (overlay-put ov 'age-of-text t)
              (push ov age-of-text--overlays)))
          (setq pos end)))
      (message "age-of-text: done (%d runs)" (length runs)))))

;;;###autoload
(define-minor-mode age-of-text-mode
  "Minor mode coloring buffer text by git-blame age at word granularity.
Warmer (`age-of-text-new-color') is newer, cooler (`age-of-text-old-color')
is older. Computed once on enable via `age-of-text-refresh'; re-run that
command after the underlying file or its history changes."
  :lighter " Age"
  (if age-of-text-mode
      (condition-case err
          (age-of-text-refresh)
        (error (age-of-text-mode -1) (signal (car err) (cdr err))))
    (age-of-text-clear)))

(provide 'age-of-text)
