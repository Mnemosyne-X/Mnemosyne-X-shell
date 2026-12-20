
#!/usr/bin/bash

run_configuration_stage() {
    local mode="${1:-normal}"

    log_section "CONFIGURATION ADAPTATION"

    case "$mode" in
        dry-run)
            log_info "Configuration adaptation skipped."
            log_info "Interactive configurators are not executed in dry-run mode."
            return 0
            ;;
        normal)
            ;;
        *)
            log_error "Unknown configuration stage mode: $mode"
            return 2
            ;;
    esac

    local monitor_configurator="$MNEMOSYNE_ROOT/scripts/configure-monitor.py"
    local temperature_configurator="$MNEMOSYNE_ROOT/scripts/configure-temperature.py"

    if [[ ! -f "$monitor_configurator" || ! -f "$temperature_configurator" ]]; then
        log_error "A configuration script is missing."
        return 1
    fi

    log_info "Starting monitor configuration."
    python3 "$monitor_configurator" || {
        log_error "Monitor configuration failed or was cancelled."
        return 1
    }

    log_success "Monitor configuration completed."

    log_info "Starting temperature sensor configuration."
    python3 "$temperature_configurator" || {
        log_error "Temperature configuration failed or was cancelled."
        return 1
    }

    log_success "Temperature configuration completed."
}
