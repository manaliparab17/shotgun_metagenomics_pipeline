#!/usr/bin/env bash

# Combine paired-end reads and run HUMAnN for each sample.

set -Eeuo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="$PROJECT_DIR/Output"
MERGED_DIR="$OUTPUT_DIR/humann_inputs"
HUMANN_DIR="$OUTPUT_DIR/humann"
THREADS="${PIPELINE_THREADS:-2}"

if ! command -v humann >/dev/null 2>&1; then
    echo "ERROR: HUMAnN is not installed or is not available in PATH."
    exit 1
fi

# Use the same sample list as the master script. Otherwise, detect trimmed reads.
if [[ "$#" -gt 0 ]]; then
    SAMPLES=("$@")
else
    shopt -s nullglob
    R1_FILES=("$OUTPUT_DIR"/*_trimmed_1.fastq.gz)
    SAMPLES=()
    for R1 in "${R1_FILES[@]}"; do
        SAMPLES+=("$(basename "$R1" _trimmed_1.fastq.gz)")
    done
fi

if [[ ${#SAMPLES[@]} -eq 0 ]]; then
    echo "ERROR: No trimmed FASTQ samples were found in $OUTPUT_DIR."
    exit 1
fi

mkdir -p "$MERGED_DIR" "$HUMANN_DIR"

for SAMPLE in "${SAMPLES[@]}"; do
    R1="$OUTPUT_DIR/${SAMPLE}_trimmed_1.fastq.gz"
    R2="$OUTPUT_DIR/${SAMPLE}_trimmed_2.fastq.gz"
    MERGED="$MERGED_DIR/${SAMPLE}_combined.fastq.gz"
    SAMPLE_OUTPUT="$HUMANN_DIR/$SAMPLE"

    if [[ ! -s "$R1" || ! -s "$R2" ]]; then
        echo "ERROR: Trimmed FASTQ files are missing for $SAMPLE."
        exit 1
    fi

    echo "Preparing HUMAnN input for $SAMPLE..."
    # HUMAnN recommends combining paired-end reads into one FASTQ input.
    # Concatenated gzip files are valid gzip streams and preserve all reads.
    cat "$R1" "$R2" > "$MERGED"
    gzip -t "$MERGED"

    mkdir -p "$SAMPLE_OUTPUT"
    echo "Running HUMAnN for $SAMPLE..."
    humann \
        --input "$MERGED" \
        --output "$SAMPLE_OUTPUT" \
        --output-basename "$SAMPLE" \
        --threads "$THREADS"
done

echo "HUMAnN stage finished for ${#SAMPLES[@]} sample(s)."
echo "Results: $HUMANN_DIR"
