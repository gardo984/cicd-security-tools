#!/bin/sh

# Configuration
NVD_URL="https://dependency-check.github.io/DependencyCheck_Builder/nvd_cache"
LOCAL_DIR="/usr/share/nginx/html/nvd_cache"  # or wherever you're storing files

# Create directory if it doesn't exist
mkdir -p ${LOCAL_DIR}

# Download metadata and data files
CURRENT_YEAR=$(date +%Y)

# Download modified feed (most recent changes)
echo "Downloading modified feed..."
wget -q "${NVD_URL}/nvdcve-modified.json.gz" -O "${LOCAL_DIR}/nvdcve-modified.json.gz"
wget -q "${NVD_URL}/nvdcve-modified.meta" -O "${LOCAL_DIR}/nvdcve-modified.meta"

# Download each year's data (2002 to current year)
for YEAR in $(seq 2002 ${CURRENT_YEAR}); do
    echo "Downloading ${YEAR} data..."
    wget -q "${NVD_URL}/nvdcve-${YEAR}.json.gz" -O "${LOCAL_DIR}/nvdcve-${YEAR}.json.gz"
    wget -q "${NVD_URL}/nvdcve-${YEAR}.meta" -O "${LOCAL_DIR}/nvdcve-${YEAR}.meta"
done

echo "Download complete!"
ls -lh ${LOCAL_DIR}/