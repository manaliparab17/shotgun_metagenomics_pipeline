# Shotgun Metagenomic Analysis

This repository brings together a set of Bash scripts for analysing paired-end shotgun metagenomic reads. It runs quality trimming, taxonomic profiling, strain-level analysis and functional profiling using fastp, MetaPhlAn, StrainPhlAn and HUMAnN.

The workflow is started with one command: `run_pipeline.sh`. It runs the stages in order and switches Conda environments after StrainPhlAn, before starting HUMAnN. Samples are processed one at a time.

## Workflow

1. **fastp** trims the paired-end reads and creates quality-control reports.
2. **MetaPhlAn** generates a taxonomic profile for each sample and saves the mapping files used by StrainPhlAn.
3. **StrainPhlAn** uses those mapping files to identify eligible clades and carry out strain-level analysis where possible.
4. **HUMAnN** profiles gene families and metabolic pathways from the trimmed reads.

## Folder layout

Keep your paired FASTQ files in `Input/`. The scripts create the output and log folders when the pipeline runs.

```text
Shotgun-Metagenomic-Analysis/
├── Input/
│   ├── sampleA_1.fastq.gz
│   ├── sampleA_2.fastq.gz
│   ├── sampleB_1.fastq.gz
│   └── sampleB_2.fastq.gz
├── Output/                 # Results from each analysis stage
├── Logs/                   # Pipeline log
├── process_sample.sh
├── run_metaphlan.sh
├── run_strainphlan.sh
├── run_humann.sh
├── run_pipeline.sh
├── .gitignore
└── README.md
```

Use matching names for each read pair. For example, `sampleA_1.fastq.gz` should have a matching `sampleA_2.fastq.gz` file. The scripts expect gzipped FASTQ files.

## Before running

The pipeline is intended for Linux or Windows Subsystem for Linux (WSL). You will need Bash, Conda, `gzip`, and the tools and reference databases listed below.

Create two Conda environments, or update the environment names in `run_pipeline.sh` to match the ones on your computer:

- **MetaPhlAn environment** (`metaphlan424_env` by default): fastp, MetaPhlAn, StrainPhlAn, `sample2markers.py` and `extract_markers.py`.
- **HUMAnN environment** (`bio_pip_env` by default): HUMAnN.

You can see your Conda environment names with:

```bash
conda env list
```

If your environments have different names, set them before running the workflow:

```bash
export METAPHLAN_ENV="your_metaphlan_environment"
export HUMANN_ENV="your_humann_environment"
```

The pipeline uses the MetaPhlAn environment for fastp, MetaPhlAn and StrainPhlAn. Once StrainPhlAn finishes, it switches to the HUMAnN environment. You do not need to activate or deactivate the environments yourself while the workflow is running.

### Reference databases

Set `METAPHLAN_DB` to the path of the MetaPhlAn database file (`.pkl`) that matches your installed version:

```bash
export METAPHLAN_DB="/path/to/metaphlan_database.pkl"
```

HUMAnN also needs its ChocoPhlAn, UniRef and utility mapping databases installed and configured. Software installation and database setup are not handled by these scripts.

## Run the pipeline

1. Install the required tools in the appropriate Conda environments.
2. Download and configure compatible reference databases.
3. Put your paired FASTQ files in `Input/`.
4. Set `METAPHLAN_DB` and update the Conda environment names if needed.
5. From the project directory, run:

```bash
bash run_pipeline.sh
```

By default, the scripts use two threads. You can change this before starting the workflow:

```bash
export PIPELINE_THREADS=2
bash run_pipeline.sh
```

The master script checks the required tools and input files before starting. It then runs each stage in sequence and stops if a required command fails. A log is saved in `Logs/`.

## Results

The main results are saved in `Output/`:

- Trimmed FASTQ files and fastp reports
- MetaPhlAn taxonomic profiles and mapping files
- StrainPhlAn marker, clade and phylogenetic results
- HUMAnN gene-family and pathway tables

## Testing and limitations

The scripts have been checked for Bash syntax errors and the workflow has been tested with mock versions of the bioinformatics commands and two synthetic paired-end samples. This checks that sample detection, stage order, file hand-offs, environment switching and error handling work as expected. It does not test the actual bioinformatics tools, database compatibility or biological results.

A few things to keep in mind:

- Samples are processed sequentially.
- StrainPhlAn may not find eligible clades in every dataset. If none are found, the workflow moves on to HUMAnN.
- For HUMAnN, the two trimmed read files are combined into one input file per sample.
- Downloading sequencing data, installing software and databases, and downstream statistical analysis are outside the scope of this workflow.
- Check the output files and software/database compatibility before using the results in a study.

Please do not commit sequencing data, database files or personal machine paths to the repository.

## Tools and documentation

- [fastp](https://github.com/OpenGene/fastp)
- [MetaPhlAn and StrainPhlAn](https://github.com/biobakery/MetaPhlAn)
- [HUMAnN](https://github.com/biobakery/humann)
