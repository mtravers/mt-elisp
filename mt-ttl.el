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
  (directory-files-recursively
   (mt-ttl--root) "\\.ttl\\'" nil
   (lambda (dir) (not (member (file-name-nondirectory dir) mt-ttl-xref-ignored-dirs)))))

(defun mt-ttl--scan (regexp &optional group)
  "Return xref items for every match of REGEXP in the ttl files.
The location is the start of GROUP (default 0)."
  (let ((group (or group 0))
        items)
    (dolist (file (mt-ttl--files))
      (let ((buf (find-buffer-visiting file)))
        (with-temp-buffer
          (if buf
              (insert-buffer-substring buf)
            (insert-file-contents file))
          (goto-char (point-min))
          (let ((case-fold-search nil))
            (while (re-search-forward regexp nil t)
              (let* ((pos (match-beginning group))
                     (line (line-number-at-pos pos))
                     (col (save-excursion (goto-char pos) (current-column)))
                     (summary (buffer-substring (line-beginning-position) (line-end-position))))
                (push (xref-make summary (xref-make-file-location file line col))
                      items)))))))
    (nreverse items)))

(defun mt-ttl--curie-regexp (curie)
  ;; CURIE not preceded/followed by another name char (trailing "." is allowed: end of statement)
  (concat "\\(?:^\\|[^" mt-ttl-curie-chars "]\\)\\(" (regexp-quote curie) "\\)"
          "\\(?:[^A-Za-z0-9_:-]\\|\\.?$\\)"))

(cl-defmethod xref-backend-definitions ((_backend (eql mt-ttl)) curie)
  ;; A definition is a statement whose subject is CURIE, i.e. it starts the line.
  (mt-ttl--scan (concat "^\\(" (regexp-quote curie) "\\)\\(?:[ \t]\\|$\\)") 1))

(cl-defmethod xref-backend-references ((_backend (eql mt-ttl)) curie)
  (mt-ttl--scan (mt-ttl--curie-regexp curie) 1))

(cl-defmethod xref-backend-identifier-completion-table ((_backend (eql mt-ttl)))
  (let (names)
    (dolist (item (mt-ttl--scan "^[A-Za-z0-9_-]*:[A-Za-z0-9_.-]+"))
      (let ((s (xref-item-summary item)))
        (when (string-match "\\`[A-Za-z0-9_-]*:[A-Za-z0-9_.-]*[A-Za-z0-9_-]" s)
          (push (match-string 0 s) names))))
    (delete-dups names)))

(defun mt-ttl-xref-setup ()
  (add-hook 'xref-backend-functions #'mt-ttl-xref-backend nil t))

(add-hook 'ttl-mode-hook #'mt-ttl-xref-setup)

(provide 'mt-ttl)
;;; mt-ttl.el ends here
