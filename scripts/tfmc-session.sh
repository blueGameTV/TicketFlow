# TicketFlow TFMC: root interactive shell integration (no automatic login policy).
# The menu alone can request closing its calling shell using exit code 42.
if [ "$(id -u)" = 0 ] && [ -n "${BASH_VERSION:-}" ]; then
    case $- in
        *i*)
            tfmc() {
                local rc=0
                command /usr/local/bin/tfmc "$@" || rc=$?
                if [ "$rc" = 42 ]; then
                    exit 0
                fi
                return "$rc"
            }
            ;;
    esac
fi
