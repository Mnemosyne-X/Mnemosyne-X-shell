
#!/usr/bin/bash

run_deployment_stage() {
    local mode="${1:-dry-run}"
    local waybar_deployer="$MNEMOSYNE_ROOT/scripts/deploy-waybar.py"
    local config_deployer="$MNEMOSYNE_ROOT/installer/engines/config-deployer.py"
    local deployment_coordinator="$MNEMOSYNE_ROOT/installer/engines/deployment-coordinator.py"

    log_section "CONFIGURATION DEPLOYMENT"

    if [[ ! -f "$config_deployer" ||
          ! -f "$waybar_deployer" ||
          ! -f "$deployment_coordinator" ]]; then
        log_error "A required deployment script is missing."
        return 1
    fi

    if [[ "$mode" == "dry-run" ]]; then
        log_info "Inspecting generic configuration deployment."
        python3 "$config_deployer" --dry-run || return 1

        log_info "Validating Waybar configuration."
        python3 "$waybar_deployer" --check || return 1

        log_info "Dry-run complete. No deployment performed."
        return 0
    fi

    if [[ "$mode" != "apply" ]]; then
        log_error "Unknown deployment mode: $mode"
        return 2
    fi

    log_warning "This stage will modify files in ~/.config."
    read -r -p "Authorize configuration deployment? [y/N] " answer

    case "$answer" in
        y|Y|yes|YES)
            ;;
        *)
            log_warning "Configuration deployment skipped."
            return 3
            ;;
    esac

    log_info "Deploying configurations through the coordinated transaction."
    python3 "$deployment_coordinator" --apply || return 1

    log_success "Configuration deployment stage completed."
}
