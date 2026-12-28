;;; *** SLIME and Lisp *************************** 

; I'm assuming using this ancient version of slime is no longer a good idea?
; (add-to-list 'load-path "/misc/repos/slime")
; (add-to-list 'load-path "/misc/repos/slime/contrib")
(setq slime-net-coding-system 'utf-8-unix)

(defun slime-common ()
  (use-package slime)
  (slime-customize)
  (slime-setup '(slime-repl))
  ;; has to come late
  (set-face-foreground 'slime-repl-output-face "darkblue")
  )

(defun mt-slime ()
  (interactive)
  (slime-common)
  (let ((current-prefix-arg '-))
    (slime)))
  
(defun slime-customize ()
  ;; put this back to how we like it
  ;; vanished?
  '(define-key inferior-slime-mode-map
    [(control return)] 'complete)
  '(define-key slime-repl-mode-map
    [(control return)] 'complete)
  )

;;; This is the more official way to start slime and it permits arguments.
;;; To use: M-- M-x slime.  Ugh.
(setq slime-lisp-implementations
      `(
	(acl-82 ("/Applications/AllegroCL64/alisp8"))
	(mcl ("/opt/reposed/ccl/dx86cl64")
	     :env ("CCL_DEFAULT_DIRECTORY=/misc/reposed/ccl"))
	(sbcl ("/opt/homebrew/bin/sbcl"))
	;; Program must be a list of separate args; ~ is not expanded.
	;; --add-opens silences a virtual-thread warning on newer JDKs.
	(abcl ("java" "--add-opens" "java.base/java.lang=ALL-UNNAMED"
	       "-jar" ,(expand-file-name "~/Downloads/abcl-bin-1.9.2/abcl.jar")
	       "--noinform"))
	;; LSW2 on stock ABCL 1.9.2 (the repo's lib/abcl-aio.jar link is dangling).
	;; Needs ~/quicklisp/local-projects/lilith.
	(lsw ("/opt/reposed/lsw2/bin/abcl" "--noinform"
	      "--eval" "(require :abcl-contrib)"
	      "--eval" "(dolist (f (directory \"/opt/reposed/lsw2/*/*.asd\")) (pushnew (make-pathname :name nil :type nil :defaults f) asdf:*central-registry* :test 'equal))"
	      "--load" "/opt/reposed/lsw2/scripts/lsw-startup.lisp")
	     :env ("JAVA_HOME=/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home"
		   ,(concat "ABCL_BOOTLIBS=" (expand-file-name "~/Downloads/abcl-bin-1.9.2"))))
	))


;;; CMULISP/ILISP
;(add-to-list 'load-path (expand-file-name "~/downloads/ilisp-5.12.0/"))
;(autoload 'cmulisp     "ilisp" "Inferior CMU Common Lisp." t)
;(setq cmulisp-program      "/usr/lib/cmucl/bin/lisp")
;;; for more, see ilisp.emacs in ilisp directory

(provide 'mt-slime)
