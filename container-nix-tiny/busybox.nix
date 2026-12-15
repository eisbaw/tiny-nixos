# Derived from ../nix-tiny/busybox.nix: the same allnoconfig BusyBox minus the applets only a VM
# needs (init, power, mounts, switch_root/pivot_root, mknod, dmesg, DHCP and interface setup).
# In a container the runtime provides /dev, /proc, mounts and networking.
{ pkgs }:
let
  applets = [
    # shell
    "ASH" "SH_IS_ASH" "ASH_ECHO" "ASH_PRINTF" "ASH_TEST" "ASH_JOB_CONTROL" "ASH_ALIAS" "ASH_GETOPTS" "ASH_CMDCMD" "ASH_OPTIMIZE_FOR_SIZE"
    "ASH_BASH_COMPAT" "FEATURE_SH_EXTRA_QUIET" "FEATURE_SH_MATH" "FEATURE_SH_READ_FRAC" "FEATURE_EDITING" "FEATURE_EDITING_HISTORY" "FEATURE_TAB_COMPLETION"
    # files
    "CAT" "CP" "FEATURE_CP_LONG_OPTIONS" "MV" "RM" "LN" "LS" "FEATURE_LS_FILETYPES" "FEATURE_LS_FOLLOWLINKS" "FEATURE_LS_RECURSIVE" "FEATURE_LS_SORTFILES" "FEATURE_LS_TIMESTAMPS" "FEATURE_LS_USERNAME" "FEATURE_HUMAN_READABLE"
    "MKDIR" "RMDIR" "TOUCH" "CHMOD" "CHOWN" "STAT" "FEATURE_STAT_FORMAT" "READLINK" "FEATURE_READLINK_FOLLOW" "DD" "DU" "DF" "FIND" "XARGS" "SYNC"
    # text
    "GREP" "FEATURE_GREP_CONTEXT" "SED" "TR" "HEAD" "TAIL" "CUT" "WC" "SORT" "UNIQ" "TEE" "PRINTF" "ECHO" "TEST" "TEST1" "TEST2" "EXPR" "SEQ" "BASENAME" "DIRNAME"
    # system
    "SU" "ID" "PS" "KILL" "FREE" "UNAME" "DATE" "ENV" "TRUE" "FALSE" "SLEEP" "FEATURE_FANCY_SLEEP" "FLOAT_DURATION" "TIMEOUT" "WHICH" "HOSTNAME" "CLEAR" "SHA256SUM"
    # DNS diagnosis for substituters
    "NSLOOKUP"
    # infrastructure
    "BUSYBOX" "FEATURE_INSTALLER" "LFS" "LONG_OPTS" "FEATURE_SUID" "FEATURE_PREFER_APPLETS" "FEATURE_SH_STANDALONE" "FEATURE_DEVPTS" "PLATFORM_LINUX"
  ];
in
pkgs.pkgsStatic.busybox.override {
  enableMinimal = true;
  extraConfig = pkgs.lib.concatMapStrings (a: "CONFIG_${a} y\n") applets + ''
    CONFIG_FEATURE_EDITING_MAX_LEN 1024
    CONFIG_FEATURE_EDITING_HISTORY 64
    CONFIG_FEATURE_COPYBUF_KB 4
    CONFIG_BUSYBOX_EXEC_PATH "/proc/self/exe"
    CONFIG_FEATURE_KILL_DELAY 0
    CONFIG_SUBST_WCHAR 63
    CONFIG_LAST_SUPPORTED_WCHAR 767
  '';
}
