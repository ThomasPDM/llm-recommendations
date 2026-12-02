#!/usr/bin/env bash
# llm/lib.sh
# Shared helpers sourced by the backend scripts (metal, cuda, cpu).
# Two jobs only: read llm/config.yaml, and resolve a model selection into
# a Hugging Face repo plus a .gguf file name. No other logic lives here.

LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${LIB_DIR}/config.yaml"

if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "ERROR: configuration file not found:"
    echo "$CONFIG_FILE"
    exit 1
fi

# Flattens the config into "dotted.key<TAB>value" lines, one per scalar.
# Understands the two-level nesting used by llm/config.yaml (top level,
# 2-space section, 4-space entry), skips comments and blank lines.
config_flatten() {
    awk '
        function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
        function unquote(s) { if (s ~ /^".*"$/) s = substr(s, 2, length(s) - 2); return s }
        /^[ \t]*#/ { next }
        /^[ \t]*$/ { next }
        {
            match($0, /[^ \t]/)
            sp = RSTART - 1
            rest = substr($0, RSTART)

            key = rest
            sub(/:.*/, "", key)
            key = trim(key)

            val = rest
            sub(/^[^:]*:/, "", val)
            val = unquote(trim(val))

            if (sp == 0) {
                cur = key
                if (val != "") print cur "\t" val
            } else if (sp == 2) {
                sub2 = key
                if (val != "") print cur "." key "\t" val
            } else if (sp == 4) {
                if (val != "") print cur "." sub2 "." key "\t" val
            }
        }
    ' "$CONFIG_FILE"
}

# Echoes the value for a dotted key ("server.port", "models.9b.repo"),
# or an empty string when the key is absent.
config_get() {
    config_flatten | awk -F'\t' -v key="$1" '$1 == key { value = $2 } END { print value }'
}

# Prints the available model presets, in the order they appear in the config.
# The MTP column marks the presets that ship a draft head, usable with -s.
model_list() {
    config_flatten | awk -F'\t' '
        $1 ~ /^models\.[^.]+\.repo$/ { name = $1; sub(/^models\./, "", name); sub(/\.repo$/, "", name); order[++n] = name; repo[name] = $2 }
        $1 ~ /^models\.[^.]+\.file$/ { name = $1; sub(/^models\./, "", name); sub(/\.file$/, "", name); file[name] = $2 }
        $1 ~ /^models\.[^.]+\.mtp$/  { name = $1; sub(/^models\./, "", name); sub(/\.mtp$/, "", name); mtp[name] = $2 }
        END {
            for (i = 1; i <= n; i++) {
                mark = (mtp[order[i]] == "true") ? "MTP" : ""
                printf "  %-6s %-4s %s  ->  %s\n", order[i], mark, repo[order[i]], file[order[i]]
            }
        }
    '
}

# Resolves a model selection into MODEL_REPO, MODEL_FILE and MODEL_MTP.
#   model_resolve 9b                       (a preset from the config)
#   model_resolve owner/repo:file.gguf     (an explicit repo and file)
# MODEL_MTP is "true" when the preset ships a draft head, empty otherwise
# (always empty for an explicit repo and file, which we cannot inspect).
model_resolve() {
    local spec="$1"

    if [[ "$spec" == *:* ]]; then
        MODEL_REPO="${spec%%:*}"
        MODEL_FILE="${spec#*:}"
        MODEL_MTP=""
    else
        MODEL_REPO="$(config_get "models.${spec}.repo")"
        MODEL_FILE="$(config_get "models.${spec}.file")"
        MODEL_MTP="$(config_get "models.${spec}.mtp")"
        if [[ -z "$MODEL_REPO" || -z "$MODEL_FILE" ]]; then
            echo "ERROR: unknown model preset: $spec"
            echo "Known presets:"
            model_list
            echo "Or pass an explicit repo and file: owner/repo:file.gguf"
            exit 1
        fi
    fi
}
