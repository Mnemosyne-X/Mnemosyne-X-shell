
#!/usr/bin/bash

run_validation_stage() {
    log_section "FINAL VALIDATION"

    log_info "Validating application manifest."
    python3 "$MNEMOSYNE_ROOT/installer/validate-manifest.py" || return 1

    log_info "Checking Python syntax."

    while IFS= read -r -d '' file; do
        python3 -c 'import ast, pathlib, sys; p = pathlib.Path(sys.argv[1]); ast.parse(p.read_text(encoding="utf-8"), filename=str(p))' "$file" || {
            log_error "Python syntax failure: $file"
            return 1
        }
    done < <(
        find "$MNEMOSYNE_ROOT/scripts" \
             "$MNEMOSYNE_ROOT/installer" \
             -type f -name '*.py' -print0
    )

    log_success "Python syntax checks passed."

    log_info "Checking shell syntax."

    while IFS= read -r -d '' file; do
        bash -n "$file" || {
            log_error "Shell syntax failure: $file"
            return 1
        }
    done < <(
        find "$MNEMOSYNE_ROOT/scripts" \
             "$MNEMOSYNE_ROOT/installer" \
             -type f -name '*.sh' -print0
    )

    log_success "Shell syntax checks passed."
    log_success "Final validation completed."
}
