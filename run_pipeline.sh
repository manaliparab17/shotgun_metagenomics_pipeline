#!/usr/bin/env bash

# Run the complete workflow with one command.
# Use the MetaPhlAn environment for the first two stages,
# then switch to the HUMAnN environment for functional profiling.

set -Eeuo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INPUT_DIR="$PROJECT_DIR/Input"
OUTPUT_DIR="$PROJECT_DIR/Output"
LOG_DIR="$PROJECT_DIR/Logs"
THREADS="${PIPELINE_THREADS:-2}"

# Change these defaults if your Conda environments have different names.
CONDA_CMD="${CONDA_CMD:-conda}"
METAPHLAN_ENV="${METAPHLAN_ENV:-metaphlan424_env}"
HUMANN_ENV="${HUMANN_ENV:-bio_pip_env}"

mkdir -p "$OUTPUT_DIR" "$LOG_DIR"
LOG_FILE="$LOG_DIR/pipeline_$(date '+%Y%m%d_%H%M%S').log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "=================================================="
echo "       Shotgun Metagenomic Analysis Pipeline"
echo "=================================================="
echo "Input directory : $INPUT_DIR"
echo "Output directory: $OUTPUT_DIR"
echo "Threads         : $THREADS"
echo "MetaPhlAn env   : $METAPHLAN_ENV"
echo "HUMAnN env      : $HUMANN_ENV"
echo "Log file        : $LOG_FILE"
echo

# Find Conda and make the 'conda activate' command available in this script.
if ! command -v "$CONDA_CMD" >/dev/null 2>&1; then
    echo "ERROR: Conda command '$CONDA_CMD' was not found."
    exit 1
fi

CONDA_BASE="$("$CONDA_CMD" info --base)"
CONDA_INIT="$CONDA_BASE/etc/profile.d/conda.sh"

if [[ ! -f "$CONDA_INIT" ]]; then
    echo "ERROR: Conda initialization file was not found: $CONDA_INIT"
    exit 1
fi

source "$CONDA_INIT"

# Activate the environment used by fastp, MetaPhlAn and StrainPhlAn.
echo
echo "Activating '$METAPHLAN_ENV'..."
if ! conda activate "$METAPHLAN_ENV"; then
    echo "ERROR: Could not activate '$METAPHLAN_ENV'."
    exit 1
fi

# Check that all required tools are available in the active environment.
for TOOL in fastp metaphlan sample2markers.py extract_markers.py strainphlan; do
    if ! command -v "$TOOL" >/dev/null 2>&1; then
        echo "ERROR: $TOOL is not installed in '$METAPHLAN_ENV'."
        exit 1
    fi
done

# StrainPhlAn requires a MetaPhlAn database compatible with its installation.
if [[ -z "${METAPHLAN_DB:-}" || ! -s "$METAPHLAN_DB" ]]; then
    echo "ERROR: Set METAPHLAN_DB to the MetaPhlAn database .pkl file."
    echo 'Example: export METAPHLAN_DB="/path/to/metaphlan_database.pkl"'
    exit 1
fi

# Find input samples and check that each R1 has a matching R2.
if [[ ! -d "$INPUT_DIR" ]]; then
    echo "ERROR: Input directory not found: $INPUT_DIR"
    exit 1
fi

shopt -s nullglob
SAMPLES=()
for R1 in "$INPUT_DIR"/*_1.fastq.gz; do
    SAMPLE="$(basename "$R1" _1.fastq.gz)"
    R2="$INPUT_DIR/${SAMPLE}_2.fastq.gz"

    if [[ ! -s "$R2" ]]; then
        echo "ERROR: Matching R2 file is missing for sample: $SAMPLE"
        exit 1
    fi

    if ! gzip -t "$R1" "$R2"; then
        echo "ERROR: FASTQ gzip validation failed for sample: $SAMPLE"
        exit 1
    fi

    SAMPLES+=("$SAMPLE")
done

if [[ ${#SAMPLES[@]} -eq 0 ]]; then
    echo "ERROR: No paired FASTQ files found."
    echo "Expected names such as sample_1.fastq.gz and sample_2.fastq.gz in Input/."
    exit 1
fi

echo
echo "Samples found: ${#SAMPLES[@]}"
printf '  %s\n' "${SAMPLES[@]}"
export PIPELINE_THREADS="$THREADS"

# Stage 1: Quality trimming and taxonomic profiling.
echo
echo "[1/3] Running fastp and MetaPhlAn in '$METAPHLAN_ENV'..."
bash "$PROJECT_DIR/run_metaphlan.sh" "${SAMPLES[@]}"

# Stage 2: Strain-level profiling. The same environment remains active.
echo
echo "[2/3] Running StrainPhlAn in '$METAPHLAN_ENV'..."
bash "$PROJECT_DIR/run_strainphlan.sh" "${SAMPLES[@]}"

# Switch environments only after StrainPhlAn has finished.
echo
echo "Switching from '$METAPHLAN_ENV' to '$HUMANN_ENV'..."
conda deactivate
if ! conda activate "$HUMANN_ENV"; then
    echo "ERROR: Could not activate '$HUMANN_ENV'."
    exit 1
fi

if ! command -v humann >/dev/null 2>&1; then
    echo "ERROR: HUMAnN is not available in '$HUMANN_ENV'."
    exit 1
fi

echo "HUMAnN version:"
humann --version

# Stage 3: Functional profiling in the HUMAnN environment.
echo
echo "[3/3] Running HUMAnN in '$HUMANN_ENV'..."
bash "$PROJECT_DIR/run_humann.sh" "${SAMPLES[@]}"

echo
echo "=================================================="
echo "Pipeline completed successfully."
echo "Samples processed: ${#SAMPLES[@]}"
echo "Results           : $OUTPUT_DIR"
echo "Log               : $LOG_FILE"
echo "=================================================="

# Return this script to the base environment before it exits.
conda deactivate
