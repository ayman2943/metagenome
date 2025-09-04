#!/bin/bash

# Activate QIIME 2 environment
source activate qiime2-<version>

# Define input and output directories
INPUT_DIR="demux/"
OUTPUT_DIR="qiime2_analysis"
KRAKEN2_DB="path_to_kraken2_db"  # Change this to the path of your Kraken2 database
METADATA_FILE="sample-metadata.tsv"
TRIM_LEFT_F=0
TRIM_LEFT_R=0
TRUNC_LEN_F=240
TRUNC_LEN_R=240
SAMPLING_DEPTH=1103

# Create output directory if it doesn't exist
mkdir -p $OUTPUT_DIR

# Import data into QIIME 2
qiime tools import \
  --type 'SampleData[PairedEndSequencesWithQuality]' \
  --input-path $INPUT_DIR \
  --input-format CasavaOneEightSingleLanePerSampleDirFmt \
  --output-path $OUTPUT_DIR/demux.qza

# Summarize and visualize the imported data
qiime demux summarize \
  --i-data $OUTPUT_DIR/demux.qza \
  --o-visualization $OUTPUT_DIR/demux.qzv

# Denoise with DADA2
qiime dada2 denoise-paired \
  --i-demultiplexed-seqs $OUTPUT_DIR/demux.qza \
  --p-trim-left-f $TRIM_LEFT_F \
  --p-trim-left-r $TRIM_LEFT_R \
  --p-trunc-len-f $TRUNC_LEN_F \
  --p-trunc-len-r $TRUNC_LEN_R \
  --o-table $OUTPUT_DIR/table.qza \
  --o-representative-sequences $OUTPUT_DIR/rep-seqs.qza \
  --o-denoising-stats $OUTPUT_DIR/denoising-stats.qza

# Visualize denoising stats
qiime metadata tabulate \
  --m-input-file $OUTPUT_DIR/denoising-stats.qza \
  --o-visualization $OUTPUT_DIR/denoising-stats.qzv

# Export representative sequences for Kraken2
qiime tools export \
  --input-path $OUTPUT_DIR/rep-seqs.qza \
  --output-path $OUTPUT_DIR/rep-seqs

# Concatenate all sequences into a single FASTA file for Kraken2
cat $OUTPUT_DIR/rep-seqs/dna-sequences.fasta > $OUTPUT_DIR/rep-seqs/combined-seqs.fasta

# Run Kraken2
kraken2 \
  --db $KRAKEN2_DB \
  --output $OUTPUT_DIR/kraken2_output.txt \
  --report $OUTPUT_DIR/kraken2_report.txt \
  --use-names \
  $OUTPUT_DIR/rep-seqs/combined-seqs.fasta

# Generate a summarized Kraken2 report
kraken2-report --db $KRAKEN2_DB $OUTPUT_DIR/kraken2_output.txt > $OUTPUT_DIR/kraken2_summary_report.txt

# Import Kraken2 report to QIIME 2
qiime tools import \
  --type 'FeatureData[Taxonomy]' \
  --input-format HeaderlessTSVTaxonomyFormat \
  --input-path $OUTPUT_DIR/kraken2_summary_report.txt \
  --output-path $OUTPUT_DIR/taxonomy.qza

# Visualize taxonomic composition
qiime taxa barplot \
  --i-table $OUTPUT_DIR/table.qza \
  --i-taxonomy $OUTPUT_DIR/taxonomy.qza \
  --m-metadata-file $METADATA_FILE \
  --o-visualization $OUTPUT_DIR/taxa-bar-plots.qzv

# Perform core metrics phylogenetic analysis
qiime phylogeny align-to-tree-mafft-fasttree \
  --i-sequences $OUTPUT_DIR/rep-seqs.qza \
  --o-alignment $OUTPUT_DIR/aligned-rep-seqs.qza \
  --o-masked-alignment $OUTPUT_DIR/masked-aligned-rep-seqs.qza \
  --o-tree $OUTPUT_DIR/unrooted-tree.qza \
  --o-rooted-tree $OUTPUT_DIR/rooted-tree.qza

qiime diversity core-metrics-phylogenetic \
  --i-phylogeny $OUTPUT_DIR/rooted-tree.qza \
  --i-table $OUTPUT_DIR/table.qza \
  --p-sampling-depth $SAMPLING_DEPTH \
  --m-metadata-file $METADATA_FILE \
  --output-dir $OUTPUT_DIR/core-metrics-results

# Perform beta diversity analysis
qiime diversity beta \
  --i-table $OUTPUT_DIR/table.qza \
  --p-metric braycurtis \
  --o-distance-matrix $OUTPUT_DIR/braycurtis-distance-matrix.qza

# Generate PCoA plots
qiime diversity pcoa \
  --i-distance-matrix $OUTPUT_DIR/braycurtis-distance-matrix.qza \
  --o-pcoa $OUTPUT_DIR/braycurtis-pcoa-results.qza

# Visualize PCoA plots
qiime emperor plot \
  --i-pcoa $OUTPUT_DIR/braycurtis-pcoa-results.qza \
  --m-metadata-file $METADATA_FILE \
  --o-visualization $OUTPUT_DIR/braycurtis-emperor.qzv

# Deactivate QIIME 2 environment
source deactivate
