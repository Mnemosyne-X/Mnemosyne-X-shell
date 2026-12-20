
#!/usr/bin/bash

run_local_bin_stage() {
    local mode="${1:-normal}"
    local installer="$MNEMOSYNE_ROOT/scripts/install-local-bin.py"

    log_section "LOCAL BIN INSTALLATION"

    if [[ ! -f "$installer" ]]; then
        log_error "Local-bin installer not found: $installer"
        return 1
    fi

    case "$mode" in
        dry-run)
            python3 "$installer" --dry-run
            ;;
        normal)
            log_warning "Local-bin deployment requires explicit authorization."
            read -r -p "Deploy project scripts to ~/.local/bin? [y/N] " answer

            case "$answer" in
                y|Y|yes|YES)
                    python3 "$installer"
                    ;;
                *)
                    log_info "Local-bin deployment skipped."
                    return 3
                    ;;
            esac
            ;;
        *)
            log_error "Unknown local-bin stage mode: $mode"
            return 2
            ;;
    esac
}
