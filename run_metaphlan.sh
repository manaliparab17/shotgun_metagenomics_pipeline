#!/usr/bin/env bash

# Run fastp and MetaPhlAn for the samples supplied by run_pipeline.sh.

set -Eeuo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
THREADS="${PIPELINE_THREADS:-2}"
INPUT_DIR="$PROJECT_DIR/Input"

# Sample names can be supplied as arguments. If none are supplied,
# discover paired FASTQ files in Input/.
if [[ "$#" -gt 0 ]]; then
    SAMPLES=("$@")
else
    shopt -s nullglob
    SAMPLES=()
    for R1 in "$INPUT_DIR"/*_1.fastq.gz; do
        SAMPLE="$(basename "$R1" _1.fastq.gz)"
        if [[ -s "$INPUT_DIR/${SAMPLE}_2.fastq.gz" ]]; then
            SAMPLES+=("$SAMPLE")
        fi
    done
fi

if [[ ${#SAMPLES[@]} -eq 0 ]]; then
    echo "ERROR: No paired FASTQ samples found in $INPUT_DIR."
    exit 1
fi

for SAMPLE in "${SAMPLES[@]}"; do
    echo "--------------------------------------------------"
    echo "Processing sample: $SAMPLE"
    echo "--------------------------------------------------"
    bash "$PROJECT_DIR/process_sample.sh" "$SAMPLE" "$THREADS"
done

echo "MetaPhlAn stage completed for ${#SAMPLES[@]} sample(s)."
