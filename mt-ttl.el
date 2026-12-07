;;; mt-ttl.el --- M-. (xref) for Turtle files  -*- lexical-binding: t -*-

;;; Gives ttl-mode an xref backend, so that with point on a CURIE like
;;; core:QuantityKind:
;;;   M-.  jumps to its definition (a line that starts with that CURIE, i.e. it is a subject)
;;;   M-?  lists every reference
;;;   M-,  goes back
;;; Searches every .ttl file under `mt-ttl-xref-root', or under the project
;;; (git) root of the current file if that is nil.  Unsaved edits in visited
;;; buffers are seen.

(require 'xref)
(require 'project)
(require 'seq)
(require 'subr-x)

(defvar mt-ttl-xref-root nil
  "Directory to search for .ttl files.  Nil means the current project root.")

(defvar mt-ttl-xref-ignored-dirs '(".git" "node_modules" "target" "build")
  "Directory names not descended into.")

(defconst mt-ttl-curie-chars "A-Za-z0-9_.:-"
  "Characters that make up a prefixed name.")

(defun mt-ttl-xref-backend () 'mt-ttl)

(defun mt-ttl--curie-at-point ()
  (save-excursion
    (skip-chars-backward mt-ttl-curie-chars)
    (let ((start (point)))
      (skip-chars-forward mt-ttl-curie-chars)
      ;; drop Turtle's trailing statement punctuation
      (skip-chars-backward "." start)
      (let ((s (buffer-substring-no-properties start (point))))
        (and (string-match-p "\\`[A-Za-z0-9_-]*:[A-Za-z0-9_]" s) s)))))

(cl-defmethod xref-backend-identifier-at-point ((_backend (eql mt-ttl)))
  (mt-ttl--curie-at-point))

(defun mt-ttl--root ()
  (expand-file-name
   (or mt-ttl-xref-root
       (when-let* ((p (project-current))) (project-root p))
       default-directory)))

(defun mt-ttl--files ()
  (let ((proj (and (not mt-ttl-xref-root) (project-current))))
    (if proj
        ;; Fast for git projects (git ls-files), and honours .gitignore.
        (seq-filter (lambda (f) (string-suffix-p ".ttl" f)) (project-files proj))
      (directory-files-recursively
       (mt-ttl--root) "\\.ttl\\'" nil
       (lambda (dir) (not (member (file-name-nondirectory dir) mt-ttl-xref-ignored-dirs)))))))

(defmacro mt-ttl--with-file-text (file &rest body)
  "Run BODY in a temp buffer holding FILE's text (unsaved edits included)."
  (declare (indent 1))
  `(let ((buf (find-buffer-visiting ,file)))
     (with-temp-buffer
       (if buf (insert-buffer-substring buf) (insert-file-contents ,file))
       (goto-char (point-min))
       (let ((case-fold-search nil)) ,@body))))

(defun mt-ttl--statement-end (bol)
  "End of the Turtle statement whose first line starts at BOL.
That is the first line ending in \".\", or else the start of the next subject."
  (save-excursion
    (goto-char bol)
    (let ((next (save-excursion
                  (forward-line 1)
                  (if (re-search-forward "^[^ \t\n#]" nil t) (match-beginning 0) (point-max)))))
      (if (re-search-forward "\\.[ \t]*\\(?:#.*\\)?$" next t) (point) next))))

(defun mt-ttl--scan (regexp &optional group with-statement)
  "Return xref items for every match of REGEXP in the ttl files.
The location is the start of GROUP (default 0).
If WITH-STATEMENT, return (ITEM . STATEMENT-TEXT) pairs instead, where the
statement is the one starting on the matched line."
  (let ((group (or group 0))
        items)
    (dolist (file (mt-ttl--files))
      (mt-ttl--with-file-text file
        ;; Count lines incrementally; `line-number-at-pos' per match is quadratic.
        (let ((line 1) (last (point-min)))
          (while (re-search-forward regexp nil t)
            (let* ((pos (match-beginning group))
                   (bol (save-excursion (goto-char pos) (line-beginning-position))))
              (setq line (+ line (count-lines last bol))
                    last bol)
              (let ((item (xref-make (buffer-substring (line-beginning-position) (line-end-position))
                                     (xref-make-file-location
                                      file line (save-excursion (goto-char pos) (current-column))))))
                (push (if with-statement
                          (cons item (buffer-substring-no-properties
                                      bol (mt-ttl--statement-end bol)))
                        item)
                      items)))))))
    (nreverse items)))

;;; Subject names, for completion.  Cached per file; a file is rescanned only
;;; when its mtime (or, if visited, its buffer's modification tick) changes.

(defvar mt-ttl--names-cache (make-hash-table :test #'equal)
  "File -> (STAMP . NAMES).")

(defun mt-ttl--stamp (file)
  (let ((buf (find-buffer-visiting file)))
    (if buf
        (buffer-modified-tick buf)
      (file-attribute-modification-time (file-attributes file)))))

(defun mt-ttl--file-names (file)
  (let ((stamp (mt-ttl--stamp file))
        (hit (gethash file mt-ttl--names-cache)))
    (if (and hit (equal (car hit) stamp))
        (cdr hit)
      (let (names)
        (mt-ttl--with-file-text file
          (while (re-search-forward "^[A-Za-z0-9_-]*:[A-Za-z0-9_.-]*[A-Za-z0-9_-]" nil t)
            (push (match-string-no-properties 0) names)))
        (puthash file (cons stamp names) mt-ttl--names-cache)
        names))))

(defun mt-ttl--all-names ()
  (let ((tbl (make-hash-table :test #'equal)))
    (dolist (f (mt-ttl--files))
      (dolist (n (mt-ttl--file-names f)) (puthash n t tbl)))
    (hash-table-keys tbl)))

(defun mt-ttl--curie-regexp (curie)
  ;; CURIE not preceded/followed by another name char (trailing "." is allowed: end of statement)
  (concat "\\(?:^\\|[^" mt-ttl-curie-chars "]\\)\\(" (regexp-quote curie) "\\)"
          "\\(?:[^A-Za-z0-9_:-]\\|\\.?$\\)"))

;;; When a term has several definitions, these rules pick the one(s) to jump to.

(defvar mt-ttl-definition-preferences
  '(;; declared an owl:Class: `a owl:Class' or `rdf:type owl:Class', possibly in a list
    "\\(?:^\\|[ \t]\\)\\(?:a\\|rdf:type\\)[ \t\n]+\\(?:[^;.]*[ \t\n,]\\)?owl:Class\\_>")
  "Rules for choosing among several definitions of a term.
Each rule is a regexp matched against a definition's whole statement, or a
function called with the statement text.  Rules are tried in order; the
first that matches at least one definition keeps just the ones it matches.
If no rule matches, every definition is offered.")

(defun mt-ttl--rule-matches-p (rule statement)
  (if (functionp rule)
      (funcall rule statement)
    (let ((case-fold-search nil)) (string-match-p rule statement))))

(defun mt-ttl--prefer (defs)
  "Narrow DEFS, a list of (ITEM . STATEMENT), by `mt-ttl-definition-preferences'."
  (or (seq-some (lambda (rule)
                  (seq-filter (lambda (d) (mt-ttl--rule-matches-p rule (cdr d))) defs))
                mt-ttl-definition-preferences)
      defs))

(cl-defmethod xref-backend-definitions ((_backend (eql mt-ttl)) curie)
  ;; A definition is a statement whose subject is CURIE, i.e. it starts the line.
  (message "mt-ttl: definitions of %S" curie)
  (let ((defs (mt-ttl--scan (concat "^\\(" (regexp-quote curie) "\\)\\(?:[ \t]\\|$\\)") 1 t)))
    (mapcar #'car (if (cdr defs) (mt-ttl--prefer defs) defs))))

(cl-defmethod xref-backend-references ((_backend (eql mt-ttl)) curie)
  (message "mt-ttl: references to %S" curie)
  (mt-ttl--scan (mt-ttl--curie-regexp curie) 1))

(cl-defmethod xref-backend-identifier-completion-table ((_backend (eql mt-ttl)))
  ;; Lazy: the prompt appears at once; names are gathered on first completion.
  (let (names done)
    (lambda (string pred action)
      (unless done
        (setq names (mt-ttl--all-names) done t))
      (complete-with-action action names string pred))))

(defun mt-ttl-xref-setup ()
  (add-hook 'xref-backend-functions #'mt-ttl-xref-backend nil t))

(add-hook 'ttl-mode-hook #'mt-ttl-xref-setup)

(provide 'mt-ttl)
;;; mt-ttl.el ends here
