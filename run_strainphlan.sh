#!/usr/bin/env bash

# Run StrainPhlAn using MetaPhlAn SAM outputs.

set -Eeuo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="$PROJECT_DIR/Output"
THREADS="${PIPELINE_THREADS:-2}"
DB_PATH="${METAPHLAN_DB:-}"

if [[ -z "$DB_PATH" || ! -s "$DB_PATH" ]]; then
    echo "ERROR: Set METAPHLAN_DB to the MetaPhlAn database .pkl file."
    exit 1
fi

# Use the sample names supplied by the master script. If this script is
# run on its own, use the SAM files currently present in Output/.
if [[ "$#" -gt 0 ]]; then
    SAMPLES=("$@")
else
    shopt -s nullglob
    SAM_FILES_FOUND=("$OUTPUT_DIR"/*.sam.bz2)
    SAMPLES=()
    for SAM in "${SAM_FILES_FOUND[@]}"; do
        SAMPLES+=("$(basename "$SAM" .sam.bz2)")
    done
fi

if [[ ${#SAMPLES[@]} -eq 0 ]]; then
    echo "ERROR: No MetaPhlAn SAM files were found."
    exit 1
fi

SAM_FILES=()
for SAMPLE in "${SAMPLES[@]}"; do
    SAM="$OUTPUT_DIR/${SAMPLE}.sam.bz2"
    PROFILE="$OUTPUT_DIR/${SAMPLE}_metaphlan_profile.txt"

    if [[ ! -s "$SAM" || ! -s "$PROFILE" ]]; then
        echo "ERROR: MetaPhlAn output is missing for $SAMPLE."
        exit 1
    fi

    SAM_FILES+=("$SAM")
done

RUN_DIR="$OUTPUT_DIR/strainphlan_$(date '+%Y%m%d_%H%M%S')"
CONSENSUS_DIR="$RUN_DIR/consensus_markers"
DISCOVERY_DIR="$RUN_DIR/clade_discovery"
MARKER_DIR="$RUN_DIR/clade_markers"
PHYLO_DIR="$RUN_DIR/phylogeny"

mkdir -p "$CONSENSUS_DIR" "$DISCOVERY_DIR" "$MARKER_DIR" "$PHYLO_DIR"

echo "Step 1: Creating consensus markers..."
sample2markers.py \
    -i "${SAM_FILES[@]}" \
    -o "$CONSENSUS_DIR" \
    -d "$DB_PATH" \
    -f bz2 \
    -n "$THREADS"

MARKER_FILES=("$CONSENSUS_DIR"/*.json.bz2)
if [[ ${#MARKER_FILES[@]} -eq 0 || ! -s "${MARKER_FILES[0]}" ]]; then
    echo "ERROR: No consensus marker files were created."
    exit 1
fi

echo "Step 2: Finding eligible clades..."
strainphlan \
    -d "$DB_PATH" \
    -s "${MARKER_FILES[@]}" \
    -o "$DISCOVERY_DIR" \
    -n "$THREADS" \
    --print_clades_only

CLADES_TSV="$DISCOVERY_DIR/print_clades_only.tsv"
if [[ ! -s "$CLADES_TSV" ]]; then
    echo "ERROR: StrainPhlAn clade report was not created."
    exit 1
fi

CLADES=()
while IFS=$'\t' read -r CLADE _; do
    if [[ -n "$CLADE" && "$CLADE" != "clade_name" ]]; then
        CLADES+=("$CLADE")
    fi
done < <(tail -n +2 "$CLADES_TSV")

if [[ ${#CLADES[@]} -eq 0 ]]; then
    echo "No eligible clades were detected. This can happen when too few samples pass filtering."
    echo "StrainPhlAn has no phylogenetic trees to generate for this dataset."
    exit 0
fi

echo "Step 3: Extracting reference markers and running strain analysis..."
for CLADE in "${CLADES[@]}"; do
    CURRENT_MARKER_DIR="$MARKER_DIR/$CLADE"
    CURRENT_PHYLO_DIR="$PHYLO_DIR/$CLADE"
    mkdir -p "$CURRENT_MARKER_DIR" "$CURRENT_PHYLO_DIR"

    extract_markers.py \
        -d "$DB_PATH" \
        -c "$CLADE" \
        -o "$CURRENT_MARKER_DIR"

    CLADE_MARKERS="$CURRENT_MARKER_DIR/${CLADE}.fna"
    if [[ ! -s "$CLADE_MARKERS" ]]; then
        echo "WARNING: Reference markers were not created for $CLADE. Skipping this clade."
        continue
    fi

    strainphlan \
        -d "$DB_PATH" \
        -m "$CLADE_MARKERS" \
        -s "${MARKER_FILES[@]}" \
        -c "$CLADE" \
        -o "$CURRENT_PHYLO_DIR" \
        -n "$THREADS" \
        --phylophlan_mode fast

done

echo "StrainPhlAn stage finished. Results: $RUN_DIR"
