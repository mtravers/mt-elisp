;;; Where I live now, this really needs improvement

-;;; Welp just figured out that using claude from emacs is always going to suck compared to the app, which I have not really used until just now. Oh well slow on the uptake. You can still use emacs to edit spec files
-

;;; Claude Code

;;; See https://github.com/manzaltu/claude-code-ide.el
'(straight-use-package '(claude-code-ide :type git :host github :repo "manzaltu/claude-code-ide.el"))

;;; TEMP turned off, has init problems
(use-package vterm)
(use-package claude-code-ide
  :straight (:type git :host github :repo "manzaltu/claude-code-ide.el")
  :bind ("C-c C-'" . claude-code-ide-menu) ; Set your favorite keybinding
  :config
  (claude-code-ide-emacs-tools-setup)) ; Optionally enable Emacs MCP tools

;;; See design/extend.md -- define functions whose bodies Claude writes on
;;; the spot the first time the form is evaluated, then caches, eg:
;;;   (claude-defun (update-packages) "Update all packages currently in use via use-package")
(require 'claude-defun)

;;; Render a Claude Code session's full JSONL transcript to readable markdown,
;;; open it in a normal, fully-scrollable buffer, and export as HTML. Works around vterm's
;;; scrollback being limited to whatever libvterm actually recorded --
;;; Claude Code's live-redrawing TUI loses most of a long session's output to
;;; in-place repaints, so vterm-copy-mode alone can't get at it. The JSONL
;;; log on disk is unaffected by any of that.
(defun my-claude-transcript-render (slug)
  "Render the most recent Claude Code session transcript for the current
project and open it in a scrollable buffer."
  (interactive "sSlug: ")
  (let* ((root (if (project-current)
                    (expand-file-name (project-root (project-current)))
                  (expand-file-name default-directory)))
         (encoded (replace-regexp-in-string "/" "-" (directory-file-name root)))
         (log-dir (expand-file-name encoded "~/.claude/projects/"))
         (jsonl (and (file-directory-p log-dir)
                     (car (sort (directory-files log-dir t "\\.jsonl\\'")
                                (lambda (a b)
                                  (time-less-p (nth 5 (file-attributes b))
                                               (nth 5 (file-attributes a))))))))
         (out ;; (make-temp-file "claude-transcript-" nil ".md")
	  (concat "claude-code/" slug ".md")
	  ))
    (unless jsonl
      (user-error "No Claude session transcript found in %s" log-dir))
    (call-process "python3" nil nil nil
                  (expand-file-name "~/bin/claude-transcript.py") jsonl out)
    (find-file out)
    (when (fboundp 'markdown-mode) (markdown-mode))
    (visual-line-mode 1)
    (view-mode 1)
    (goto-char (point-max))
    (markdown-export-and-preview)))

(defun my-claude-transcript-setup-key ()
  (when (string-prefix-p "*claude-code[" (buffer-name))
    (local-set-key (kbd "C-c C-r") #'my-claude-transcript-render)))
(add-hook 'vterm-mode-hook #'my-claude-transcript-setup-key)
(add-hook 'eat-mode-hook #'my-claude-transcript-setup-key)
