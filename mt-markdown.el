;;; The new lingua franca, deserves its own file

(use-package markdown-mode)

;;; Markdown export via pandoc, styled by markdown-export-style.html.
;;; Used as `markdown-command' (set in .emacs).
(defvar mt-markdown-style-file
  (expand-file-name "markdown-export-style.html"
                    (file-name-directory (or load-file-name buffer-file-name))))

(defun mt-markdown-title ()
  "The buffer's first heading, else its file name, else its buffer name."
  (save-excursion
    (goto-char (point-min))
    (if (re-search-forward "^#+[ \t]+\\(.+?\\)[ \t#]*$" nil t)
        (match-string-no-properties 1)
      (if buffer-file-name
          (file-name-base buffer-file-name)
        (buffer-name)))))

(defun mt-markdown-pandoc (begin end output-buffer)
  (let ((title (mt-markdown-title)))
    (call-process-region begin end "/opt/homebrew/bin/pandoc" nil (list output-buffer nil) nil
                         "-s" "-f" "gfm"
                         "--metadata" (concat "pagetitle=" title)
                         "-H" mt-markdown-style-file)))

;;; Send markdown-export output to a temp dir (mirroring the source path) instead of next to the source.
(defun mt-markdown-export-file-name (orig &optional extension)
  "Like ORIG `markdown-export-file-name', but under <tmp>/md-export/."
  (when-let ((name (funcall orig extension)))
    (let ((file (expand-file-name (concat "md-export" (expand-file-name name))
                                  temporary-file-directory)))
      (make-directory (file-name-directory file) t)
      file)))


;;; Since export goes to a temp dir, rewrite relative src= paths (images etc.) to file:// URLs.
(defvar mt-markdown-export-source-dir nil
  "Directory of the markdown buffer being exported, bound during `markdown-export'.")

(defun mt-markdown-export-bind-source-dir (orig &rest args)
  (let ((mt-markdown-export-source-dir default-directory))
    (apply orig args)))

(advice-add 'markdown-export :around #'mt-markdown-export-bind-source-dir)

(defun mt-markdown-resolve-src (src dir)
  "Return an absolute file path for local SRC relative to DIR, or nil to leave it alone.
A /-rooted SRC that doesn't exist is tried relative to DIR (old paste-image links)."
  (cond ((string-match-p "\\`\\(?:[a-zA-Z][a-zA-Z0-9+.-]*:\\|#\\|//\\)" src) nil)
        ((string-prefix-p "/" src)
         (let ((local (expand-file-name (substring src 1) dir)))
           (and (not (file-exists-p src)) (file-exists-p local) local)))
        (t (expand-file-name src dir))))

(defun mt-markdown-absolutize-srcs ()
  "Rewrite local src attributes in the export buffer to absolute file:// URLs."
  (when mt-markdown-export-source-dir
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward "\\bsrc=\"\\([^\"]+\\)\"" nil t)
        (when-let ((path (mt-markdown-resolve-src (match-string 1) mt-markdown-export-source-dir)))
          (replace-match (concat "file://" path) t t nil 1))))))

(add-hook 'markdown-after-export-hook #'mt-markdown-absolutize-srcs)

(advice-add 'markdown-export-file-name :around #'mt-markdown-export-file-name)

;;; Like M-x git-link but produces markdown suitable for pasting in Logseq
(defun git-link-markdown ()
  (interactive)
  (git-link (git-link--remote) nil nil)
  (let ((url (current-kill 0))
	(text (buffer-name)))
    (kill-new (format "[%s](%s)" text url))))

(provide 'mt-markdown)
