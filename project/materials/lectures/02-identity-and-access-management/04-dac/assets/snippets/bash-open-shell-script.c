@@ 1572
static int
open_shell_script (char *script_name)
{
@@
  fd = open (filename, O_RDONLY);
  if ((fd < 0) && (errno == ENOENT) && (absolute_program (filename) == 0))
@@
