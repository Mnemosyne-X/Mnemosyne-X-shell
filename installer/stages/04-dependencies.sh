
#!/usr/bin/bash

run_dependency_stage() {
    local mode="${1:-normal}"

    log_section "DEPENDENCY INSTALLATION"

    case "$mode" in
        dry-run)
            package_manager_run --dry-run
            ;;
        normal)
            package_manager_run
            ;;
        *)
            log_error "Unknown dependency stage mode: $mode"
            return 2
            ;;
    esac
}
