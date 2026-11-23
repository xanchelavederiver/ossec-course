@@ 185
	    } else if (!strcasecmp("include", tok)) {
		D(("*PAM_F_INCLUDE*"));
		pam_include = 1;
		substack = 0;
	    } else if (!strcasecmp("substack", tok)) {
		D(("*PAM_F_SUBSTACK*"));
		pam_include = 1;
		substack = 1;
@@ 201
	    if (pam_include) {
		if (substack) {
		    res = _pam_add_handler(pamh, PAM_HT_SUBSTACK, other,
				stack_level, module_type, actions, tok,
				0, NULL, 0);
@@ 212
		if (_pam_load_conf_file(pamh, tok, this_service, module_type,
		    include_level + 1, stack_level + substack
@@ 217
		    ) == PAM_SUCCESS)
		    continue;
