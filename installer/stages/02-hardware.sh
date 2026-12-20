
#!/usr/bin/bash

run_hardware_stage() {
    log_section "HARDWARE DETECTION"

    local detector="$MNEMOSYNE_ROOT/scripts/detect-hardware.sh"

    if [[ ! -f "$detector" ]]; then
        log_error "Hardware detection script not found."
        return 1
    fi

    if [[ ! -x "$detector" ]]; then
        log_error "Hardware detection script is not executable."
        return 1
    fi

    log_info "Running monitor hardware detection."

    "$detector"

    log_success "Hardware detection completed."
}
