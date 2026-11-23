@@ 1083
#ifdef USE_PAM
	/*
	 * Don't set the real UID for PAM...
	 */
	if (!anyflag && use_pam) {
		if (sflg) {
			cp = agetpass_stdin ();
			if (cp == NULL) {
				exit (E_FAILURE);
			}
			do_pam_passwd_non_interactive ("passwd", name, cp);
			erase_pass (cp);
		} else {
			do_pam_passwd (name, qflg, kflg);
		}
		exit (E_SUCCESS);
	}
#endif				/* USE_PAM */
