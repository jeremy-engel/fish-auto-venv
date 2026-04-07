# ~/.config/fish/functions/__auto_node_env.fish
# Automatically switches Node.js versions using fnm or nvm based on .nvmrc/.node-version files.

function __auto_node_env --on-event fish_prompt
    # --- Detect node version manager (cached) ---
    if not set -q __auto_node_manager
        if command -q fnm
            set -g __auto_node_manager fnm
        else if functions -q nvm
            set -g __auto_node_manager nvm
        else
            set -g __auto_node_manager none
        end
    end
    if test "$__auto_node_manager" = none
        return 0
    end

    # Initialize tracking list for failed roots if it doesn't exist
    set -q __auto_node_failed_roots; or set -g __auto_node_failed_roots

    # --- Walk up to find .nvmrc or .node-version ---
    set -l current_dir (pwd)
    set -l node_project_root ""
    set -l version_file ""
    set -l temp_dir $current_dir
    while test "$temp_dir" != /
        if test -f "$temp_dir/.nvmrc"
            set node_project_root $temp_dir
            set version_file .nvmrc
            break
        else if test -f "$temp_dir/.node-version"
            set node_project_root $temp_dir
            set version_file .node-version
            break
        end
        set temp_dir (dirname $temp_dir)
    end
    # Check root directory
    if test -z "$node_project_root"
        if test -f "/.nvmrc"
            set node_project_root /
            set version_file .nvmrc
        else if test -f "/.node-version"
            set node_project_root /
            set version_file .node-version
        end
    end

    set -l activated_root ""
    if set -q __auto_node_activated_root
        set activated_root $__auto_node_activated_root
    end

    # --- OPTIMIZATION 1: Skip known failed roots ---
    if test -n "$node_project_root"; and contains -- "$node_project_root" $__auto_node_failed_roots
        return 0
    end

    # --- OPTIMIZATION 2: Skip if state hasn't changed (same active project) ---
    if test -n "$node_project_root"; and test "$node_project_root" = "$activated_root"
        return 0
    end

    # --- OPTIMIZATION 3: Skip if outside project and no tracked node env active ---
    if test -z "$node_project_root"; and test -z "$activated_root"
        return 0
    end

    # --- State has changed, proceed with activation/deactivation logic ---

    # --- Deactivation Logic ---
    if test -n "$activated_root"; and begin
            test -z "$node_project_root"; or test "$node_project_root" != "$activated_root"
        end
        switch $__auto_node_manager
            case fnm
                fnm use default --silent-if-unchanged 2>/dev/null
            case nvm
                nvm use default 2>/dev/null
        end
        set -e __auto_node_activated_root
        set activated_root ""
    end

    # --- Activation Logic ---
    if test -n "$node_project_root"; and test "$node_project_root" != "$activated_root"
        set -l node_version (string trim < "$node_project_root/$version_file")
        if test -z "$node_version"
            if not contains -- "$node_project_root" $__auto_node_failed_roots
                set -a __auto_node_failed_roots "$node_project_root"
            end
            return 0
        end

        set -l switch_status 1
        switch $__auto_node_manager
            case fnm
                fnm use $node_version --silent-if-unchanged 2>/dev/null
                set switch_status $status
            case nvm
                nvm use $node_version 2>/dev/null
                set switch_status $status
        end

        if test $switch_status -eq 0
            set -g __auto_node_activated_root "$node_project_root"
            # Remove from failed list if previously failed
            set -l idx (contains -i -- "$node_project_root" $__auto_node_failed_roots)
            if test $status -eq 0
                set -e __auto_node_failed_roots[$idx]
            end
        else
            if not contains -- "$node_project_root" $__auto_node_failed_roots
                set -a __auto_node_failed_roots "$node_project_root"
            end
        end
    end

    return 0
end
