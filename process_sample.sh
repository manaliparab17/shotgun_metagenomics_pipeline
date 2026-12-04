#!/usr/bin/env bash

# Quality trimming with fastp, followed by taxonomic profiling with MetaPhlAn.

set -Eeuo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SAMPLE="${1:?Usage: bash process_sample.sh SAMPLE_NAME [THREADS]}"
THREADS="${2:-${PIPELINE_THREADS:-2}}"
INPUT_DIR="$PROJECT_DIR/Input"
OUTPUT_DIR="$PROJECT_DIR/Output"

R1="$INPUT_DIR/${SAMPLE}_1.fastq.gz"
R2="$INPUT_DIR/${SAMPLE}_2.fastq.gz"
TRIM_R1="$OUTPUT_DIR/${SAMPLE}_trimmed_1.fastq.gz"
TRIM_R2="$OUTPUT_DIR/${SAMPLE}_trimmed_2.fastq.gz"

if [[ ! -s "$R1" || ! -s "$R2" ]]; then
    echo "ERROR: Input FASTQ files are missing for $SAMPLE."
    exit 1
fi

mkdir -p "$OUTPUT_DIR"

echo "Running fastp for $SAMPLE..."
fastp \
    -i "$R1" \
    -I "$R2" \
    -o "$TRIM_R1" \
    -O "$TRIM_R2" \
    -h "$OUTPUT_DIR/${SAMPLE}_fastp.html" \
    -j "$OUTPUT_DIR/${SAMPLE}_fastp.json" \
    --thread "$THREADS"

if [[ ! -s "$TRIM_R1" || ! -s "$TRIM_R2" ]]; then
    echo "ERROR: fastp did not create both trimmed FASTQ files for $SAMPLE."
    exit 1
fi

echo "Running MetaPhlAn for $SAMPLE..."
metaphlan \
    "$TRIM_R1","$TRIM_R2" \
    --input_type fastq \
    --nproc "$THREADS" \
    --mapout "$OUTPUT_DIR/${SAMPLE}_metaphlan_mapout.bz2" \
    -s "$OUTPUT_DIR/${SAMPLE}.sam.bz2" \
    -o "$OUTPUT_DIR/${SAMPLE}_metaphlan_profile.txt"

if [[ ! -s "$OUTPUT_DIR/${SAMPLE}_metaphlan_profile.txt" || ! -s "$OUTPUT_DIR/${SAMPLE}.sam.bz2" ]]; then
    echo "ERROR: MetaPhlAn outputs are missing for $SAMPLE."
    exit 1
fi

echo "Finished sample: $SAMPLE"
