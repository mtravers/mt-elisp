;;; -*- lexical-binding: t -*-

;;; TODO Clojure comments should begin "; " instead of ";"
;;; TODO Magit or Magit TODO extension for debugging stmts "(prn :"

;;; ☒□ Packages □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;; (require 'package)
;; (add-to-list 'package-archives
;;              '("melpa-stable" . "https://stable.melpa.org/packages/") t)

(defvar mt-elisp-directory (file-name-directory load-file-name))

;; ;;; ☒□ Projectile □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒


;; ;;; Added 8/13/2020, stille exploring!
;; ;;; https://github.com/bbatsov/projectile
;; (use-package projectile)
;; (define-key projectile-mode-map (kbd "C-c p") 'projectile-command-map)

;; ;;; This organizes buffers by project, which is Obviously the Right Thing, but it's so slow as to be unusable. Pity.
;; ;;; https://github.com/purcell/ibuffer-projectile
;; '(use-package ibuffer-projectile)
;; '(add-hook 'ibuffer-hook
;;     (lambda ()
;;       (ibuffer-projectile-set-filter-groups)
;;       (unless (eq ibuffer-sorting-mode 'alphabetic)
;;         (ibuffer-do-sort-by-alphabetic))))


;; ;;; ☒□ Magit □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(use-package magit)

;; Requires brew install rg,
;; Requires some customization esp with npm-based projects
;; TODO magit-todos-branch-list-merge-base-ref has to be the right one of main or master, not sure how to do that
(use-package magit-todos)
(magit-todos-mode)

(use-package git-link)			;M-x git-link to get github links to source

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

;;; Like M-x git-link but produces markdown suitable for pasting in Logseq
(defun git-link-markdown ()
  (interactive)
  (git-link (git-link--remote) nil nil)
  (let ((url (current-kill 0))
	(text (buffer-name)))
    (kill-new (format "[%s](%s)" text url))))

;;; Better with git-link-open-in-browser to t 


;;; Speaking of Logseq
(require 'logseq-hacks)


;;; I think this is doing all this unnecessary reubuilding? Anyway, off for now, see what happens
'(use-package forge
   :after magit)

;; ;;; Customizations for reference. Note other kinds of project structure
;; ;;; are likely to require changes to magit-todos-exclude-globs, otherwise
;; ;;; it picks up crap (it's supposed to only pick up tracked files but
;; ;;; that is broken apparently).

;;  ;; '(magit-git-executable "/usr/local/bin/git")
;;  ;; '(magit-todos-branch-list t)
;;  ;; '(magit-todos-exclude-globs (quote ("/resources/*")))
;;  ;; '(magit-todos-keyword-suffix ":?")
;;  ;; '(magit-todos-scanner (quote magit-todos--scan-with-rg))

;;  ;; TODO would be nice if this was settable per-project but that looks hard
;;  ;; for custom keywords
;; ;;  '(magit-todos-keywords (quote ("TODO" "HHH")))
;; ;; (custom-set-variables  '(magit-todos-keywords (quote ("TODO" "TEMP" "HHH" "OBSO"))))

;; ;;; ☒□ DIRED □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;;; See mt-hacks

;;; Show READMEs, via a weird Pandoc trick. Customized to also show notes.org, might be other common ones.
;;; TODO does a bad job on links in .md files, might be worth fixing
(straight-use-package
 '(dired-show-readme
   :host gitlab
   :repo "kisaragi-hiu/dired-show-readme"))

(add-hook 'dired-mode-hook #'dired-show-readme-mode)

;; ;;; ☒□ PDFs □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;; ;;; Requires  M-x pdf-tools-install (once per installation)
(use-package pdf-tools)

(add-to-list 'auto-mode-alist '("\\.pdf$" . pdf-view-mode))

;; ;;; ☒□ Clojure □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(require 'mt-cider-new)

;; (setq load-prefer-newer t)

;; ;;; autocompile
;; ;;; Note: library has stupid rule that it will only REcompile
;; ;; (require 'auto-compile)
;; ;; (auto-compile-on-load-mode)
;; ;; (auto-compile-on-save-mode)

;; ;;; ☒□ Common Lisp □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(require 'mt-slime)
(require 'mt-el-hacks)
;;; TODO apples-mode is broken and this won't load, so it is diked
;;;(require 'mt-mac-hacks)			;TODO conditionalize
(require 'mt-punctual)

(use-package ttl-mode
  :mode "\\.ttl\\'")
(require 'mt-ttl)			;M-. for .ttl files
;; (require 'mt-inversions)
;; (require 'mt-ucs)

;; (cond ((eq system-type 'gnu/linux)
;;        (require 'init-ubuntu))
;;       ((eq system-type 'darwin)
;;        (require 'init-mac)))

;; ;;; ☒□ various formats □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(use-package yaml-mode)
;; (use-package svg)

;;; ☒□ R □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;;; TEMP causing init problems
;(use-package ess)

;;; ☒□ Customizations □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;;; Enable alt-control-arrowkeys for moving between panes
;;; Should work but doesn't
;;; (windmove-default-keybindings '(meta control))
;; (global-set-key (vector (list 'meta 'control 'down)) 'windmove-down)
;; (global-set-key (vector (list 'meta 'control 'up)) 'windmove-up)
;; (global-set-key (vector (list 'meta 'control 'left)) 'windmove-left)
;; (global-set-key (vector (list 'meta 'control 'right)) 'windmove-right)

;; (setq windmove-wrap-around t )
;; (put 'set-goal-column 'disabled nil)

;;; Completions
(dynamic-completion-mode t)

;;; Key customization
(define-key ctl-x-map "\C-r" 'revert-buffer)  ;C-x C-r is revert buffer
;; ;;Z is too close to X for this to exist there:
;; (global-unset-key "\C-z")
;; ;; Set up the keyboard so the delete key on both the regular keyboard
;; ;; and the keypad delete the character under the cursor and to the right
;; ;; under X, instead of the default, backspace behavior.
;; (global-set-key [delete] 'delete-char)
;; (global-set-key [kp-delete] 'delete-char)
;; (global-set-key (kbd "C-x C-b") 'ibuffer)
;; (global-set-key (kbd "M-s") 'ispell-word) ;was a bunch of regex highlight stuff that i never used eg hi-lock-face-buffer
;; (global-set-key (kbd "C-x g") 'magit-status)

;; ;; turn on font-lock mode
;; (global-font-lock-mode t)
;; ;; enable visual feedback on selections
;; (setq-default transient-mark-mode t)

;; always end a file with a newline
(setq require-final-newline t)

;; ;; I keep hitting this accidently
;; (put 'downcase-region 'disabled nil)

;; ;;; This isn't sticking, so try again
;; (setq indent-tabs-mode nil)
;; (setq tab-width 2)

;; (autoload 'ibuffer "ibuffer" "List buffers." t)



;; ;;; Bell controls:
;; (setq visible-bell nil)
;; ;;; Flash modeline instead of a beep
(setq ring-bell-function (lambda ()
 			   (invert-face 'mode-line)
 			   (run-with-timer 0.1 nil 'invert-face 'mode-line)))

(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(fill-column 100)
 '(grep-find-ignored-directories (quote ("SCCS" "RCS" "CVS" "MCVS" ".svn" ".git" ".hg" ".bzr" "_MTN" "_darcs" "{arch}" "logs" "log")))
 '(ibuffer-formats (quote ((mark modified read-only " " (name 30 30 :left :elide) " " (size 9 -1 :right) " " (mode 16 16 :left :elide) " " filename-and-process) (mark " " (name 16 -1) " " filename))))
 '(ido-show-dot-for-dired t)
 '(mode-line-format (quote ("%e" (:eval (if (display-graphic-p) #(" " 0 1 (help-echo "mouse-1: Select (drag to resize)
mouse-2: Make current window occupy the whole frame
mouse-3: Remove current window from display")) #("-" 0 1 (help-echo "mouse-1: Select (drag to resize)
mouse-2: Make current window occupy the whole fr ame
mouse-3: Remove current window from display")))) mode-line-mule-info mode-line-client mode-line-modified mode-line-remote mode-line-frame-identification mode-line-buffer-identification #("   " 0 3 (help-echo "mouse-1: Select (drag to resize)
mouse-2: Make current window occupy the whole frame
mouse-3: Remove current window from display")) mode-line-position (vc-mode vc-mode) #("  " 0 2 (help-echo "mouse-1: Select (drag to resize)
mouse-2: Make current window occupy the whole frame
mouse-3: Remove current window from display")) mode-line-modes (which-func-mode ("" which-func-format #(" " 0 1 (help-echo "mouse-1: Select (drag to resize)
mouse-2: Make current window occupy the whole frame
mouse-3: Remove current window from display")))) (global-mode-string ("" global-mode-string #(" " 0 1 (help-echo "mouse-1: Select (drag to resize)
mouse-2: Make current window occupy the whole frame
mouse-3: Remove current window from display")))) "  " (:eval (propertize (format-time-string "%m/%d %H:%M") (quote help-echo) (concat (format-time-string "%c; ") (emacs-uptime "Uptime:%hh")))) (:eval (unless (display-graphic-p) #("-%-" 0 3 (help-echo "mouse-1: Select (drag to resize)
mouse-2: Make current window occupy the whole frame
mouse-3: Remove current window from display")))))))
 '(ns-alternate-modifier (quote none))
 '(ns-command-modifier (quote meta))
 '(org-export-preserve-breaks t)
 '(safe-local-variable-values (quote ((Package . CL-PPCRE) (Base . 10) (Package . DRAKMA) (Syntax . COMMON-LISP) (package . net\.aserve) (Package . CCL) (encoding . utf-8))))
 '(send-mail-function (quote smtpmail-send-it))
 '(smtpmail-smtp-server "smtp.gmail.com")
 '(smtpmail-smtp-service 587)
 '(tramp-default-method "scpx")
 )

;;; ☒□ Themes □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(when window-system

  ; TODO nice to get this one working again
  ; (add-to-list 'custom-theme-load-path "/opt/mt/repos/emacs-color-theme-solarized/")
  ; (load-theme 'solarized t)

  (use-package zenburn-theme)
  (load-theme 'zenburn t)
 )

;; (defun invert-theme ()
;;   (interactive)
;;   (set-frame-parameter nil 'background-mode (if darkness 'light 'dark))
;;   (enable-theme 'solarized)
;;   (setf darkness (not darkness)))


;;; ☒□ Fonts and Unicode □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(prefer-coding-system 'utf-8)

;;; Nicer fonts

(add-hook 'text-mode-hook (lambda () (variable-pitch-mode t))) ;+++ unfortunately this turns it on for html
(add-hook 'eww-mode-hook (lambda () (variable-pitch-mode t)))

;;; temp out
;; (add-hook 'org-mode-hook
;; 	  (lambda ()
;; 	    (variable-pitch-mode t))))

;;; Wrap text and org

(add-hook 'text-mode-hook
           '(lambda ()
 	     (toggle-truncate-lines 0)
 	     (toggle-word-wrap 1)))

;;; ☒□ Shell □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(add-hook 'shell-mode-hook
	  (lambda ()
	    (set-buffer-process-coding-system 'mule-utf-8 'mule-utf-8)))

;;; Trying out vterm - didn't past cost/benefit test, sorry
;;; (use-package vterm)
;;; see in .bashrc: PROMPT_COMMAND='echo -ne "\033]0;${PWD##*/}\007"'
;;; relies on customization (setq vterm-buffer-name-string "*vterm %s*")
;;; TODO make schnell that uses vterm
;;; + colors work right, prompts are better
;;; - Does not tell emacs about cd like M-x shell, that's quite a disadvantage
;;; - normal keybindings like C-p don't work
;;; - C-s doesn't work, not obvious how to search back.

;;; ☒□ Smart quotes □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;; ;;; These are more trouble then they are worth, so turned off
;; ;; (require 'smart-quotes)
;; ;; (add-hook 'text-mode-hook (lambda () (turn-on-smart-quotes)))
;; ;;  ;;; html-mode-hook runs text-mode-hook, which is seems wrong, but this compensates for some of the lossage
;; ;; (add-hook 'html-mode-hook (lambda () (turn-off-smart-quotes))))

;;; ☒□ Org mode □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;; (global-set-key "\C-cl" 'org-store-link)
;; (global-set-key "\C-cc" 'org-capture)
;; (global-set-key "\C-ca" 'org-agenda)
;; (global-set-key "\C-cb" 'org-iswitchb)
;; (global-set-key "\M-`" 'other-window)	;Make M-` follow Mac convention, roughly

;; ;;; autocomplete needs to work
;; (add-hook 'org-mode-hook
;; 	  (lambda (&rest ignore)
;; 	    (outline-flag-region (point) (+ (point) 1) nil) ;opens subtree at point
;; 	    (define-key org-mode-map
;; 	      [(control return)] 'complete)))

;; ;;; Bind Meta-option-Y to formatted-yank, which preserves bolt/italic/links etc.
;; (add-hook 'org-mode-hook
;; 	  (lambda (&rest ignore)
;; 	    (define-key org-mode-map
;; 	      ;; (meta option y), aka [134217893]
;; 	      (kbd "M-¥") 'formatted-yank)))

;; ;;; export stopped working, this I am hoping fixes it.
;; ;(require 'org-loaddefs)

;;; ☒□ File management  □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

;;; IDO mode, makes find file more autocompletey
(require 'ido)
(ido-mode t)

;; (eval-after-load 'tramp
;;  '(progn
;;     ;; Allow to use: /sudo:user@host:/path/to/file
;;     (add-to-list 'tramp-default-proxies-alist
;; 		  '(".*" "\\`.+\\'" "/ssh:%h:"))))


(require 'saveplace) ; Saves and restores location within files
(setq-default save-place t)

;;; Show full pathnames in frame header
(setq frame-title-format
      '((:eval (if (buffer-file-name)
                   (abbreviate-file-name (buffer-file-name))
                 "%b"))))

;;; Put auto-save and backup files out of band
;;; https://ogbe.net/emacsconfig.html
;;; Backup seems to only sometimes work, not sure why
;;; Breaks recover session, argh
;;; 12/5/2017 this was my old customization, I'm going to try more aggresive auto-save
;; (defvar backup-dir (expand-file-name "~/.emacs.d/emacs_backup/"))

;; (setq backup-directory-alist (list (cons ".*" backup-dir)))
(defvar autosave-dir (expand-file-name "~/.emacs.d/autosave/"))
(setq auto-save-list-file-prefix autosave-dir)
(setq auto-save-file-name-transforms `((".*" ,autosave-dir t)))
;; (setq tramp-backup-directory-alist backup-directory-alist)
;; (setq tramp-auto-save-directory autosave-dir)


;;; Backups – http://www.emacswiki.org/emacs/BackupDirectory
;;; +++ Seems broken – moved to proper customization.
;; (setq
;;    backup-by-copying t      ; don't clobber symlinks
;;    backup-directory-alist
;;     '(("." . "~/.saves"))    ; don't litter my fs tree (something is smashing this var, it's now  ((".*" . "/var/folders/pg/y132_m3s05gdxrjggbt4_2280000gp/T/")))
;;    delete-old-versions t
;;    delete-by-moving-to-trash t
;;    kept-new-versions 6
;;    kept-old-versions 2
;;    version-control t)

;; (setq backup-directory-alist
;;       `((".*" . ,temporary-file-directory)))
;; (setq auto-save-file-name-transforms
;;       `((".*" ,temporary-file-directory t)))




;; ;;; ☒□ Java □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(setq c-basic-offset 4)
(setq indent-tabs-mode nil)
(setq tab-width 2)

(defun java-mode-untabify ()
  (save-excursion
      (goto-char (point-min))
      (while (re-search-forward "[ \t]+$" nil t)
        (delete-region (match-beginning 0) (match-end 0)))
      (goto-char (point-min))
      (if (search-forward "\t" nil t)
          (untabify (1- (point)) (point-max))))
  nil)

(add-hook 'java-mode-hook
          '(lambda ()
             (make-local-variable 'write-contents-hooks)
             (add-hook 'write-contents-hooks 'java-mode-untabify)))

;; ;;; ☒□ TypeScript □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(use-package typescript-mode)

;;; Emacs 29 only, and still not quite working
;;; https://github.com/orzechowskid/tsx-mode.el/tree/emacs29
;;; https://git.savannah.gnu.org/cgit/emacs.git/tree/admin/notes/tree-sitter/starter-guide?h=feature/tree-sitter
(defun tsx ()
  (use-package eglot)
  (use-package coverlay)
  (use-package origami)
  (load "~/Downloads/css-in-js-mode.el")
  (use-package corfu)
  (load "~/.emacs.d/straight/repos/corfu/extensions/corfu-popupinfo.el")
  (straight-use-package '(tsi :type git :host github :repo "orzechowskid/tsi.el"))
  (straight-use-package '(tsx-mode :type git :host github :repo "orzechowskid/tsx-mode.el" :branch "emacs29"))
  (setq tsx-mode-use-css-in-js nil)	;this requires a different grammar which I don't have?
  (tsx-mode t)
  (add-to-list 'auto-mode-alist '("\\.tsx$" . tsx-mode))

  ;; Assorted tweaks towards working (not yet)
  )

;;; Apparently this just works? Above unnecessary?
(add-to-list 'auto-mode-alist '("\\.tsx$" . tsx-ts-mode))

;; ;;; ☒□ Terraform  □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(use-package terraform-mode)


;; ;;; ☒□ Misc language support  □☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒□☒

(add-to-list 'auto-mode-alist '("\\.m$" . octave-mode))
(add-to-list 'auto-mode-alist '("\\.sparql$" . sparql-mode))
(add-to-list 'auto-mode-alist '("\\.rq$" . sparql-mode))
(add-to-list 'auto-mode-alist '("\\.pl\\'" . prolog-mode)) ;Prolog, not Perl

;; (require 'paren)

;; (setq show-paren-style 'expression) ; looks good with non-bold show-paren-match face
;; ;(setq show-paren-style 'parenthesis)
;; (show-paren-mode 1)
;; (setq show-paren-delay 0.33)

;; ;;; Dash is a documentation browser (Mac only)

;; ;;; TODO if this works, use it elsewhere se https://github.com/jwiegley/use-package#key-binding
;; (use-package dash-at-point
;;   :bind ("\C-cd" . dash-at-point))

;; ;;; For consistency with cider – "comint" is meaningless
(defun shell-clear-buffer ()
  (interactive)
  (comint-clear-buffer))


;; Annotation, provisional
(use-package annotate)
(annotate-mode)


;;; From Cat I Farted and not verified
(defun set-project-background-color (color)
  "Set the background color for the current project."
  (interactive "sEnter background color (e.g., #ffffff): ")
  (let ((dir-locals-file (concat (locate-dominating-file default-directory ".dir-locals.el")
                                 ".dir-locals.el")))
    (with-temp-file dir-locals-file
      (insert (format "((nil . ((eval . (set-face-background 'default \"%s\")))))" color)))
    (message "Background color set for project: %s" color)))


;;; See https://github.com/copilot-emacs/copilot.el
(defun copilot ()
  (interactive)
  (use-package editorconfig)
  (use-package jsonrpc)
  ;(load "/opt/reposed/copilot.el/copilot-balancer.el")
  ;(load "/opt/reposed/copilot.el/copilot.el")
  (use-package copilot
    :straight (:host github :repo "copilot-emacs/copilot.el" :files ("*.el"))
    :ensure t)
  (add-hook 'prog-mode-hook 'copilot-mode)
  (define-key copilot-completion-map (kbd "<tab>") 'copilot-accept-completion)
  (copilot-login))

; (copilot)

;;; Neither fo these are working, argh

;;; ChatGPT https://github.com/emacs-openai/chatgpt
;;; the use-package for this is fucked for some reason
;;; not clear this works
;;; TODO for fucks sake use var-pitch font
(defun chatgpt ()
  (interactive)
  (add-to-list 'load-path "/opt/reposed/openai")
  (use-package request)
  (use-package tblui)
  (load "/opt/reposed/chatgpt/chatgpt.el")
  (setq openai-key (getenv "OPENAI_API_KEY"))
  )

;;; ChatGPT

;;; TODO need to install openai package, argh
'(use-package chatgpt
  :straight (chatgpt :type git :host github :repo "emacs-openai/chatgpt"))
;; (setq openai-key "...") ; in mt-secrets
;; (openai-completion "I wonder what Lenin would say" #'print :model "babbage-002")


;;; Then M-x chatgpt
  
;;; Claude Code

;;; See https://github.com/manzaltu/claude-code-ide.el
'(straight-use-package '(claude-code-ide :type git :host github :repo "manzaltu/claude-code-ide.el"))

;;; if build problems: brew install cmake libtool
(use-package vterm)
(use-package claude-code-ide
  :straight (:tyoe git :host github :repo "manzaltu/claude-code-ide.el")
  :bind ("C-c C-'" . claude-code-ide-menu) ; Set your favorite keybinding
  :config
  (claude-code-ide-emacs-tools-setup)) ; Optionally enable Emacs MCP tools

;;; Dafny
;;; see https://github.com/boogie-org/boogie-friends
(use-package boogie-friends :ensure t)
;;; redundandt with eglot?
;(setq flycheck-dafny-executable "/opt/homebrew/bin/dafny")
(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs '(dafny-mode "dafny" "server")))
(add-hook 'dafny-mode-hook #'eglot-ensure)

;;; Reaper

(defun reaper ()
  (interactive)
  (startup-shell "*reaper*"  "." "reaper"))

(provide 'mt-init)
