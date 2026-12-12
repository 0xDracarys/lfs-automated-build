#!/bin/bash

################################################################################
# LFS Automated Builder - Main Build Script
# Entrypoint for Cloud Run Job container
# 
# This script:
#   - Reads build configuration from LFS_CONFIG_JSON environment variable
#   - Validates Firebase Admin SDK and credentials
#   - Logs build start/end to Firestore
#   - Executes LFS build stages (Chapter 5 & 6)
#   - Uploads output to Google Cloud Storage
################################################################################

set -eo pipefail  # Remove -u to allow undefined variables in diagnostics

# ============================================================================
# STARTUP DIAGNOSTICS - Run BEFORE any other code
# ============================================================================
echo "=================================================="
echo "🚀 LFS BUILD SCRIPT STARTING"
echo "=================================================="
echo "📋 Environment Diagnostics:"
echo "  - Hostname: $(hostname)"
echo "  - User: $(whoami)"
echo "  - Working Directory: $(pwd)"
echo "  - Script Location: ${BASH_SOURCE[0]:-$0}"
echo ""
echo "🔍 PATH Diagnostics:"
echo "  - PATH: $PATH"
echo "  - which gcloud: $(which gcloud 2>&1 || echo 'NOT FOUND in PATH')"
echo "  - /usr/bin/gcloud exists: $(test -f /usr/bin/gcloud && echo 'YES' || echo 'NO')"
echo "  - /usr/local/bin/gcloud exists: $(test -f /usr/local/bin/gcloud && echo 'YES' || echo 'NO')"
echo ""
echo "📦 Installed Tools:"
echo "  - bash: $(bash --version | head -n 1)"
echo "  - node: $(node --version 2>&1 || echo 'NOT FOUND')"
echo "  - npm: $(npm --version 2>&1 || echo 'NOT FOUND')"
echo "  - python3: $(python3 --version 2>&1 || echo 'NOT FOUND')"
echo "  - jq: $(jq --version 2>&1 || echo 'NOT FOUND')"
if command -v gcloud &>/dev/null; then
    echo "  - gcloud: $(gcloud --version 2>&1 | head -n 1)"
elif [ -f "/usr/bin/gcloud" ]; then
    echo "  - gcloud: FOUND at /usr/bin/gcloud but NOT in PATH"
    echo "    Version: $(/usr/bin/gcloud --version 2>&1 | head -n 1)"
else
    echo "  - gcloud: ❌ NOT FOUND ANYWHERE"
fi
echo ""
echo "📁 Directory Structure:"
echo "  - /app: $(ls -lah /app 2>&1 | head -5)"
echo "  - /app/helpers: $(ls -lah /app/helpers 2>&1 | head -5)"
echo "=================================================="
echo ""

# ============================================================================
# Color Codes for Output
# ============================================================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# ============================================================================
# Configuration & Environment Variables
# ============================================================================

# Script directories
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${PROJECT_ROOT:-.}"
HELPER_SCRIPTS_DIR="${HELPER_SCRIPTS_DIR:-${SCRIPT_DIR}/helpers}"
LOG_DIR="${LOG_DIR:-${PROJECT_ROOT}/logs}"
OUTPUT_DIR="${OUTPUT_DIR:-${PROJECT_ROOT}/output}"

# LFS directories - USE STANDARD LFS PATHS (critical for build)
# Standard LFS uses /mnt/lfs as the build root
LFS_MNT="${LFS_MNT:-/mnt/lfs}"
LFS_SRC="${LFS_SRC:-${LFS_MNT}/sources}"

# Build configuration from environment
LFS_CONFIG_JSON="${LFS_CONFIG_JSON:-}"
BUILD_ID="${BUILD_ID:-}"
GCS_BUCKET="${GCS_BUCKET:-alfs-bd1e0-builds}"
GCS_BUCKET_NAME="${GCS_BUCKET_NAME:-${GCS_BUCKET}}"
PROJECT_ID="${PROJECT_ID:-alfs-bd1e0}"
GOOGLE_APPLICATION_CREDENTIALS="${GOOGLE_APPLICATION_CREDENTIALS:-}"

# Build settings (can be overridden from config)
LFS_VERSION="${LFS_VERSION:-12.0}"
MAKEFLAGS="${MAKEFLAGS:--j$(nproc)}"
BUILD_TIMEOUT="${BUILD_TIMEOUT:-3600}"
CHAPTER5_TIMEOUT="${CHAPTER5_TIMEOUT:-1800}"
CHAPTER6_TIMEOUT="${CHAPTER6_TIMEOUT:-1800}"

# Logging
LOG_FILE="${LOG_DIR}/build-${BUILD_ID:-unknown}.log"
FIRESTORE_LOG_FILE="${LOG_DIR}/firestore-${BUILD_ID:-unknown}.log"

# Counters
BUILD_START_TIME=""
BUILD_END_TIME=""
ERRORS_COUNT=0
WARNINGS_COUNT=0

# ============================================================================
# Logging Functions
# ============================================================================

log_info() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${GREEN}[INFO]${NC} ${timestamp} - ${message}" | tee -a "$LOG_FILE"
}

log_warn() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${YELLOW}[WARN]${NC} ${timestamp} - ${message}" | tee -a "$LOG_FILE"
    ((WARNINGS_COUNT++))
}

log_error() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${RED}[ERROR]${NC} ${timestamp} - ${message}" | tee -a "$LOG_FILE"
    ((ERRORS_COUNT++))
}

log_debug() {
    local message="$1"
    if [ "${DEBUG:-0}" == "1" ]; then
        local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
        echo -e "${CYAN}[DEBUG]${NC} ${timestamp} - ${message}" | tee -a "$LOG_FILE"
    fi
}

log_section() {
    local section="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "\n${BLUE}========================================${NC}" | tee -a "$LOG_FILE"
    echo -e "${BLUE}[${section}]${NC} ${timestamp}" | tee -a "$LOG_FILE"
    echo -e "${BLUE}========================================${NC}\n" | tee -a "$LOG_FILE"
}

# ============================================================================
# Initialization Functions
# ============================================================================

init_directories() {
    log_info "Initializing directories..."
    
    mkdir -p "$LOG_DIR"
    mkdir -p "$OUTPUT_DIR"
    mkdir -p "$LFS_SRC"
    mkdir -p "$LFS_MNT"
    
    # Write log header
    {
        echo "========================================"
        echo "LFS Automated Build Log"
        echo "========================================"
        echo "Start Time: $(date)"
        echo "Build ID: ${BUILD_ID:-unknown}"
        echo "LFS Version: ${LFS_VERSION}"
        echo "========================================"
    } > "$LOG_FILE"
    
    log_info "Directories initialized"
}

parse_config() {
    log_info "Parsing configuration..."
    
    # If LFS_CONFIG_JSON is provided, parse it
    if [ -n "$LFS_CONFIG_JSON" ]; then
        log_info "Found LFS_CONFIG_JSON, parsing..."
        
        # Validate JSON
        if ! echo "$LFS_CONFIG_JSON" | jq empty 2>/dev/null; then
            log_warn "Invalid JSON in LFS_CONFIG_JSON, using defaults"
        else
            # Extract build parameters from JSON
            BUILD_ID=$(echo "$LFS_CONFIG_JSON" | jq -r '.buildId // empty')
            LFS_VERSION=$(echo "$LFS_CONFIG_JSON" | jq -r '.lfsVersion // "12.0"')
            PROJECT_ID=$(echo "$LFS_CONFIG_JSON" | jq -r '.projectId // "alfs-bd1e0"')
            GCS_BUCKET_NAME=$(echo "$LFS_CONFIG_JSON" | jq -r '.gcsBucket // "alfs-bd1e0-builds"')
            
            local project_name=$(echo "$LFS_CONFIG_JSON" | jq -r '.projectName // "unknown"')
            local email=$(echo "$LFS_CONFIG_JSON" | jq -r '.email // "unknown"')
            local include_glibc=$(echo "$LFS_CONFIG_JSON" | jq -r '.buildOptions.includeGlibcDev // false')
            local include_kernel=$(echo "$LFS_CONFIG_JSON" | jq -r '.buildOptions.includeKernel // false')
            local optimize_size=$(echo "$LFS_CONFIG_JSON" | jq -r '.buildOptions.optimizeSize // false')
        fi
    fi
    
    # Auto-generate BUILD_ID if not set
    if [ -z "$BUILD_ID" ]; then
        BUILD_ID="build-$(date +%Y%m%d-%H%M%S)-$(head -c 8 /dev/urandom | base64 | tr -dc 'a-zA-Z0-9' | head -c 8)"
        log_info "Auto-generated BUILD_ID: $BUILD_ID"
    fi
    
    # Ensure required variables have defaults
    LFS_VERSION="${LFS_VERSION:-12.0}"
    PROJECT_ID="${PROJECT_ID:-alfs-bd1e0}"
    GCS_BUCKET_NAME="${GCS_BUCKET_NAME:-alfs-bd1e0-builds}"
    
    log_info "Configuration loaded:"
    log_info "  Build ID: $BUILD_ID"
    log_info "  LFS Version: $LFS_VERSION"
    log_info "  Project ID: $PROJECT_ID"
    log_info "  GCS Bucket: $GCS_BUCKET_NAME"
    
    return 0
}

verify_firebase() {
    log_info "Verifying Firebase setup..."
    
    # Allow skipping gcloud check via environment variable
    if [ "${SKIP_GCLOUD_CHECK:-false}" == "true" ]; then
        log_warn "Skipping gcloud verification (SKIP_GCLOUD_CHECK=true)"
        return 0
    fi
    
    # Check if gcloud is installed (try multiple methods)
    GCLOUD_PATH=""
    if command -v gcloud &> /dev/null; then
        GCLOUD_PATH=$(command -v gcloud)
    elif [ -f "/usr/bin/gcloud" ]; then
        GCLOUD_PATH="/usr/bin/gcloud"
        export PATH="/usr/bin:$PATH"
    fi
    
    if [ -z "$GCLOUD_PATH" ]; then
        log_error "gcloud CLI is not installed or not in PATH"
        log_error "PATH=$PATH"
        return 1
    fi
    
    log_info "gcloud CLI found at: $GCLOUD_PATH"
    log_info "gcloud version: $($GCLOUD_PATH --version | head -n 1)"
    
    # Check for service account credentials
    if [ -z "$GOOGLE_APPLICATION_CREDENTIALS" ]; then
        log_warn "GOOGLE_APPLICATION_CREDENTIALS not set, will use gcloud default credentials"
    else
        if [ ! -f "$GOOGLE_APPLICATION_CREDENTIALS" ]; then
            log_error "Service account credentials file not found: $GOOGLE_APPLICATION_CREDENTIALS"
            return 1
        fi
        log_info "Service account credentials found: $GOOGLE_APPLICATION_CREDENTIALS"
    fi
    
    # Verify firestore access
    if [ -n "$PROJECT_ID" ]; then
        if gcloud firestore databases list --project="$PROJECT_ID" &>/dev/null; then
            log_info "Firestore access verified for project: $PROJECT_ID"
        else
            log_warn "Could not verify Firestore access for project: $PROJECT_ID"
        fi
    fi
    
    return 0
}

verify_build_tools() {
    log_info "Verifying build tools..."
    
    # Note: Using actual command names, not package names
    # texinfo package provides 'makeinfo' command
    # diffutils package provides 'diff' command
    local required_tools=(gcc g++ make bison flex makeinfo gawk patch diff)
    local missing_tools=()
    
    for tool in "${required_tools[@]}"; do
        if ! command -v "$tool" &> /dev/null; then
            missing_tools+=("$tool")
        else
            log_debug "  ✓ $tool found"
        fi
    done
    
    if [ ${#missing_tools[@]} -gt 0 ]; then
        log_error "Missing required build tools: ${missing_tools[*]}"
        return 1
    fi
    
    log_info "All required build tools verified"
    return 0
}

# ============================================================================
# Firestore Logging Functions
# ============================================================================

write_firestore_log() {
    local stage="$1"
    local status="$2"
    local message="$3"
    
    if [ -z "$PROJECT_ID" ] || [ -z "$BUILD_ID" ]; then
        log_warn "Cannot write to Firestore: PROJECT_ID or BUILD_ID not set"
        return 1
    fi
    
    log_debug "Writing to Firestore: stage=$stage, status=$status"
    
    # Create JSON payload
    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    local log_entry="{
        \"timestamp\": \"$timestamp\",
        \"stage\": \"$stage\",
        \"status\": \"$status\",
        \"message\": \"$message\",
        \"errors\": $ERRORS_COUNT,
        \"warnings\": $WARNINGS_COUNT
    }"
    
    # Write to temporary file for reference
    echo "$log_entry" >> "$FIRESTORE_LOG_FILE"
    
    # Use gcloud to write to Firestore
    gcloud firestore documents create \
        buildLogs \
        --project="$PROJECT_ID" \
        --data="$log_entry" \
        2>/dev/null || {
        log_warn "Failed to write log to Firestore (gcloud method)"
        write_firestore_log_via_helper "$stage" "$status" "$message"
    }
}

write_firestore_log_via_helper() {
    local stage="$1"
    local status="$2"
    local message="$3"
    
    if [ -f "${HELPER_SCRIPTS_DIR}/firestore-logger.js" ]; then
        log_debug "Using Node.js helper to write to Firestore"
        node "${HELPER_SCRIPTS_DIR}/firestore-logger.js" \
            "$BUILD_ID" \
            "$stage" \
            "$status" \
            "$message" \
            "$PROJECT_ID" \
            2>/dev/null || log_warn "Node.js helper failed to write log"
    fi
}

update_build_status() {
    local status="$1"
    local error_msg="${2:-}"
    
    if [ -z "$PROJECT_ID" ] || [ -z "$BUILD_ID" ]; then
        log_warn "Cannot update build status: PROJECT_ID or BUILD_ID not set"
        return 1
    fi
    
    log_info "Updating build status to: $status"
    
    # Prepare update data
    local update_data="status=$status"
    if [ "$status" == "building" ] && [ -z "$BUILD_START_TIME" ]; then
        BUILD_START_TIME=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
        update_data="${update_data},startedAt=$BUILD_START_TIME"
    elif [ "$status" == "completed" ] || [ "$status" == "error" ]; then
        BUILD_END_TIME=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
        update_data="${update_data},completedAt=$BUILD_END_TIME"
        if [ -n "$error_msg" ]; then
            update_data="${update_data},error=$error_msg"
        fi
    fi
    
    # ── Create-or-update: manual/cloud runs may have no app-created doc yet ──
    if gcloud firestore documents describe "builds/$BUILD_ID" \
        --project="$PROJECT_ID" >/dev/null 2>&1; then
        gcloud firestore documents update "builds/$BUILD_ID" \
            --project="$PROJECT_ID" \
            --update="$update_data" \
            2>/dev/null || log_warn "Failed to update status doc via gcloud"
    else
        gcloud firestore documents create "builds/$BUILD_ID" \
            --project="$PROJECT_ID" \
            --data="$update_data" \
            2>/dev/null || log_warn "Failed to create status doc via gcloud"
    fi
}

# ============================================================================
# LFS Build Stage Functions
# ============================================================================

chapter_5_toolchain() {
    log_section "LFS Chapter 5: Preparing Temporary Tools (Toolchain)"
    
    echo "Starting Chapter 5: Building temporary tools and cross-compiler..."
    log_info "Chapter 5: Toolchain construction"
    
    # Record start
    write_firestore_log "chapter5" "started" "Starting Chapter 5: Building temporary tools" || true

    # ────────────────────────────────────────────────────────────────────────
    # Start background log streamer so the web UI shows live progress
    # ────────────────────────────────────────────────────────────────────────
    STREAMER_PID=""
    if [ -f "${SCRIPT_DIR}/helpers/log-streamer.js" ] && command -v node &>/dev/null; then
        log_info "Starting background log streamer..."
        node "${SCRIPT_DIR}/helpers/log-streamer.js" \
            "${BUILD_ID}" "${PROJECT_ID}" "${LOG_FILE}" \
            >> /tmp/streamer.log 2>&1 &
        STREAMER_PID=$!
        log_info "Log streamer started (PID ${STREAMER_PID})"
    else
        log_info "Log streamer not available — skipping"
    fi
    
    # ========================================================================
    # ALWAYS DO REAL BUILD - NO MORE PLACEHOLDERS!
    # Set ENABLE_FULL_BUILD=true by default
    # ========================================================================
    ENABLE_FULL_BUILD="${ENABLE_FULL_BUILD:-true}"
    
    if [ "${ENABLE_FULL_BUILD}" = "true" ]; then
        log_info "🏗️  REAL BUILD MODE - Starting ACTUAL LFS compilation"
        log_info "⏱️  This will take 2-3 hours for Chapter 5"
        log_info "📦 Output will be 500MB-2GB (NOT placeholder!)"
        
        # ====================================================================
        # SETUP LFS ENVIRONMENT (Standard LFS approach)
        # ====================================================================
        log_info "Setting up LFS environment..."
        
        # CRITICAL: Use standard LFS directory structure
        # LFS_MNT is already set to /mnt/lfs at top of script
        export LFS="${LFS_MNT}"
        export LFS_SRC="${LFS_SRC}"
        
        # Create /mnt if it doesn't exist
        if [ ! -d "/mnt" ]; then
            mkdir -p /mnt
            chmod 755 /mnt
            log_info "Created /mnt directory"
        fi
        
        # Create LFS root directory structure (COMPLETE LFS STRUCTURE)
        mkdir -p "${LFS}"
        mkdir -p "${LFS_SRC}"
        
        # Create all required top-level directories per LFS spec
        mkdir -p "${LFS}"/{etc,var,bin,lib,sbin,tools}
        
        # Create lib64 for x86_64 architecture
        case $(uname -m) in
            x86_64) mkdir -p "${LFS}/lib64" ;;
        esac
        
        # Create usr subdirectories
        mkdir -p "${LFS}/usr"/{bin,lib,sbin,include}
        
        # Set proper permissions on sources directory (sticky bit)
        chmod a+wt "${LFS_SRC}"
        
        # CRITICAL: Create /tools symlink (standard LFS approach)
        # This allows binutils/gcc to install to /tools which points to $LFS/tools
        if [ ! -e "/tools" ]; then
            ln -sv "${LFS}/tools" /tools
            log_info "Created /tools -> ${LFS}/tools symlink"
        fi
        
        # Set LFS environment variables (standard LFS)
        set +h  # Disable bash hash function
        umask 022  # Set file creation mask
        export LFS_TGT="$(uname -m)-lfs-linux-gnu"
        export LC_ALL=POSIX
        export PATH="/tools/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        export MAKEFLAGS="${MAKEFLAGS:--j$(nproc)}"
        
        log_info "LFS Environment configured:"
        log_info "  - LFS=$LFS"
        log_info "  - LFS_TGT=$LFS_TGT"
        log_info "  - LFS_SRC=$LFS_SRC"
        log_info "  - PATH=$PATH"
        log_info "  - MAKEFLAGS=$MAKEFLAGS"
        log_info "  - /tools -> $(readlink /tools 2>/dev/null || echo 'not a symlink')"
        
        # Source the real build script
        if [ -f "${SCRIPT_DIR}/lfs-chapter5-real.sh" ]; then
            log_info "Executing real Chapter 5 build script..."
            # Source the script to inherit all environment variables
            source "${SCRIPT_DIR}/lfs-chapter5-real.sh"
            # Call main function after sourcing
            main
            local result=$?
            
        # ── Stop log streamer ──────────────────────────────────────────────
            if [ -n "${STREAMER_PID}" ]; then
                kill "${STREAMER_PID}" 2>/dev/null || true
                wait "${STREAMER_PID}" 2>/dev/null || true
                log_info "Log streamer stopped"
            fi

            if [ $result -eq 0 ]; then
                log_info "✅ Chapter 5 REAL build completed successfully"
                write_firestore_log "chapter5" "completed" "Chapter 5: Real toolchain construction completed" || true
                return 0
            else
                log_error "❌ Chapter 5 REAL build failed with code $result"
                write_firestore_log "chapter5" "failed" "Chapter 5: Real build failed" || true
                return $result
            fi
        else
            # Stop streamer on error path too
            if [ -n "${STREAMER_PID}" ]; then
                kill "${STREAMER_PID}" 2>/dev/null || true
            fi
            log_error "❌ Real build script not found: ${SCRIPT_DIR}/lfs-chapter5-real.sh"
            log_error "Cannot proceed with real build!"
            return 1
        fi
    fi
    
    # If we got here without returning, something went wrong
    log_error "❌ PLACEHOLDER BUILDS ARE DISABLED!"
    log_error "This script now ONLY does REAL builds"
    log_error "If you're seeing this, the real build script was not found or failed!"
    return 1
}

chapter_6_chroot() {
    log_section "LFS Chapter 6: Installing Basic System Software"
    
    echo "Starting Chapter 6: Installing system packages in chroot..."
    log_info "Chapter 6: System software installation"
    
    # Record start
    write_firestore_log "chapter6" "started" "Starting Chapter 6: Building system packages" || true
    
    # ========================================================================
    # PLACEHOLDER: Chapter 6 Build Commands
    # ========================================================================
    # In a real implementation, this section would contain:
    # - Preparing a new root filesystem
    # - Entering the chroot environment
    # - Building each LFS package:
    #   * Basic utilities (gettext, patch, etc.)
    #   * Glibc (final)
    #   * GCC (final)
    #   * Binutils (final)
    #   * System utilities (man-db, tar, etc.)
    #   * Compression tools
    #   * File utilities
    #   * More...
    # ========================================================================
    
    log_info "Preparing filesystem for chroot..."
    if [ ! -d "$LFS_MNT" ]; then
        mkdir -p "$LFS_MNT"
        log_info "Created mount directory: $LFS_MNT"
    fi
    
    log_info "LFS Chapter 6 - Building temporary tools"
    
    if [ -f "${SCRIPT_DIR}/build-minimal-bootable.sh" ]; then
        log_info "Executing real Chapter 6 build script (build-minimal-bootable)..."
        
        # Execute script with environment variables
        export LFS="${LFS_MNT}"
        export LFS_TGT="${LFS_TGT}"
        export MAKEFLAGS="${MAKEFLAGS}"
        
        if bash "${SCRIPT_DIR}/build-minimal-bootable.sh"; then
            log_info "Chapter 6 script completed successfully"
        else
            log_error "Chapter 6 script failed"
            return 1
        fi
    else
        log_error "build-minimal-bootable.sh not found in ${SCRIPT_DIR}"
        return 1
    fi
    
    log_info "Chapter 6 completed successfully"
    write_firestore_log "chapter6" "completed" "Chapter 6: System software installation completed"
    
    # ========================================================================
    # Chapter 6.5: Basic daily-driver tools (git/ping/ifconfig/ssh/procps/...)
    # Env-gated: set ENABLE_BASIC_TOOLS=false to skip (default ON).
    # ========================================================================
    if [ "${ENABLE_BASIC_TOOLS:-true}" = "true" ]; then
        if [ -f "${SCRIPT_DIR}/lfs-basic-tools.sh" ]; then
            log_info "Chapter 6.5: Building basic tool set (git, ping, ifconfig, ssh...)"
            write_firestore_log "chapter6-basic-tools" "started" "Building basic tools (git/ping/ifconfig/ssh/procps)" || true
            if bash "${SCRIPT_DIR}/lfs-basic-tools.sh"; then
                log_info "Basic tools completed"
                write_firestore_log "chapter6-basic-tools" "completed" "Basic tools installed: git curl ssh ping ifconfig ps free top htop nano less which strace" || true
            else
                # NON-FATAL by design: a tools failure must never cost the main artifact.
                # The system ships anyway (like build #1) — marked so the UI can show it.
                log_error "Basic tools had failures - SHIPPING SYSTEM ANYWAY (non-fatal)"
                write_firestore_log "chapter6-basic-tools" "warning" "Basic tools build had failures; system still ships (basic tools may be partial)" || true
            fi
        else
            log_warn "lfs-basic-tools.sh not found - skipping basic tools"
        fi
    fi
    
    return 0
}

chapter_7_bootloader() {
    log_section "LFS Chapter 7: System Configuration & Bootloader"
    
    echo "Starting Chapter 7: System configuration..."
    log_info "Chapter 7: System configuration"
    
    # Record start
    write_firestore_log "chapter7" "started" "Starting Chapter 7: System configuration and bootloader"
    
    log_info "  Step 1: Configuring system settings and standard directories..."
    
    # Create standard symlinks for LFS 12.0 / WSL compatibility
    rm -rf "${LFS_MNT}/bin" "${LFS_MNT}/lib" "${LFS_MNT}/sbin" || true
    ln -sfn usr/bin "${LFS_MNT}/bin"
    ln -sfn usr/lib "${LFS_MNT}/lib"
    ln -sfn usr/sbin "${LFS_MNT}/sbin"
    
    # Create required system files for WSL
    log_info "Creating /etc/passwd and /etc/group..."
    mkdir -p "${LFS_MNT}/etc"
    cat > "${LFS_MNT}/etc/passwd" << "EOF"
root:x:0:0:root:/root:/bin/bash
EOF
    cat > "${LFS_MNT}/etc/group" << "EOF"
root:x:0:
EOF

    log_info "Creating WSL configuration (/etc/wsl.conf)..."
    cat > "${LFS_MNT}/etc/wsl.conf" << "EOF"
[user]
default=root

[boot]
systemd=false

# v3.1 WSL-import lesson: without this, WSL injects the Windows PATH into the
# guest and /init prints "Failed to translate 'C:\...'" for every entry.
[interop]
appendWindowsPath=false
EOF
    # v3.1: an ABSENT /etc/fstab makes WSL init print
    # "Processing /etc/fstab with mount -a failed" on every launch — an empty
    # fstab keeps mount -a a happy no-op.
    cat > "${LFS_MNT}/etc/fstab" << "EOF"
# WSL rootfs — no additional mounts (created by the WSL runtime).
EOF

    log_info "Creating network configuration..."
    echo "lfs-custom" > "${LFS_MNT}/etc/hostname"
    cat > "${LFS_MNT}/etc/hosts" << "EOF"
127.0.0.1  localhost
::1        localhost
127.0.1.1  lfs-custom.localdomain lfs-custom
EOF

    log_info "  Step 2: Finishing system configuration..."
    # We do not install GRUB because WSL does not use GRUB.
    log_info "Skipping GRUB as this build is tailored for WSL / Container environments."
    
    # ========================================================================
    # Step 3: Custom LFS Welcome Experience (neofetch banner, prompt, help)
    # ========================================================================
    log_info "  Step 3: Installing custom LFS welcome banner and shell config..."
    
    mkdir -p "${LFS_MNT}/root"
    
    # --- Welcome banner (neofetch-style) ---
    cat > "${LFS_MNT}/etc/lfs-welcome.sh" << 'WELCOME_EOF'
#!/bin/bash
# Login banner.
# printf is used instead of `echo -e` on purpose: printf always interprets
# \033, whereas echo's -e is not portable. The previous art also contained a
# backtick, which inside a double-quoted echo starts command substitution and
# swallowed the rest of the line — that is why v3.6 printed a literal
# "\033[0m" on screen. No backticks here, and every field has a fallback so a
# missing /proc shows "unavailable" instead of a blank.
RST='\033[0m'; BOLD='\033[1m'; DIM='\033[2m'
G='\033[1;32m'; Y='\033[1;33m'; B='\033[1;34m'; C='\033[1;36m'; W='\033[1;37m'

KERNEL=$(uname -r 2>/dev/null) || KERNEL=unknown
ARCH=$(uname -m 2>/dev/null) || ARCH=x86_64
HOSTNAME=$(cat /etc/hostname 2>/dev/null) || HOSTNAME=lfs-custom

SHELL_VER=$(bash --version 2>/dev/null | head -1 | sed 's/.*version //' | cut -d' ' -f1)
[ -n "$SHELL_VER" ] || SHELL_VER=unknown

GCC_VER=$(gcc --version 2>/dev/null | head -1 | awk '{print $NF}')
[ -n "$GCC_VER" ] || GCC_VER='not installed'

if [ -r /proc/meminfo ]; then
    MEM_TOTAL=$(awk '/MemTotal/ {printf "%.0f MB", $2/1024}' /proc/meminfo)
    # MemAvailable exists on 3.14+; fall back to MemFree on anything older.
    MEM_FREE=$(awk '/MemAvailable/ {printf "%.0f MB", $2/1024; f=1} END {exit !f}' /proc/meminfo) \
        || MEM_FREE=$(awk '/MemFree/ {printf "%.0f MB", $2/1024}' /proc/meminfo)
    MEM_LINE="${MEM_FREE} free / ${MEM_TOTAL} total"
else
    MEM_LINE='unavailable (no /proc)'
fi

# Squeeze the padding and (R)/(TM) suffixes out of the CPU model string.
CPU_MODEL=$(awk -F': ' '/model name/ {print $2; exit}' /proc/cpuinfo 2>/dev/null \
    | sed 's/(R)//g; s/(TM)//g; s/[[:space:]]\+/ /g; s/^ //; s/ $//')
[ -n "$CPU_MODEL" ] || CPU_MODEL='unknown'
NCPU=$(nproc 2>/dev/null) || NCPU='?'
PKG_COUNT=$(ls /usr/bin 2>/dev/null | wc -l | tr -d ' ')

printf '\n'
printf "${B}%s${RST}\n" '        .--.'
printf "${B}%s${RST}    ${W}%s${RST}\n" '       |o_o |' 'Linux From Scratch 12.0'
printf "${B}%s${RST}    ${DIM}%s${RST}\n" '       |:_/ |' 'Cloud-Built Custom System'
printf "${B}%s${RST}\n" '      //   \ \'
printf "${B}%s${RST}   ${G}%s${RST} ${DIM}%s${RST}\n" '     (|     | )' '✓' "Built by Sam's LFS Pipeline"
printf "${B}%s${RST}   ${G}%s${RST} ${DIM}%s${RST}\n" '    / ._   _. \' '✓' 'Google Cloud Run (8 vCPU)'
printf "${B}%s${RST}   ${G}%s${RST} ${DIM}%s${RST}\n" '    \___)=(___/' '✓' 'Compiled entirely from source'
printf '\n'

printf "  ${C}${BOLD}%s${RST}\n" "$HOSTNAME"
printf "  ${DIM}%s${RST}\n" '──────────────────────────'
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'OS'        'LFS 12.0 (Custom)'
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'Kernel'    "$KERNEL"
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'Arch'      "$ARCH"
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'Shell'     "Bash ${SHELL_VER}"
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'GCC'       "$GCC_VER"
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'CPU'       "${CPU_MODEL} (${NCPU} cores)"
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'Memory'    "$MEM_LINE"
printf "  ${Y}%-10s${RST} ${W}%s${RST}\n" 'Packages'  "${PKG_COUNT} (in /usr/bin)"
printf '\n'
printf "  ${DIM}%s ${W}%s${RST}${DIM} %s${RST}\n" 'Type' 'help' 'to see available commands'
printf '\n'
printf '  \033[40m  \033[41m  \033[42m  \033[43m  \033[44m  \033[45m  \033[46m  \033[47m  '"${RST}"'\n'
printf '  \033[100m  \033[101m  \033[102m  \033[103m  \033[104m  \033[105m  \033[106m  \033[107m  '"${RST}"'\n'
printf '\n'
WELCOME_EOF
    chmod +x "${LFS_MNT}/etc/lfs-welcome.sh"
    
    # --- /etc/profile ---
    cat > "${LFS_MNT}/etc/profile" << 'PROFILE_EOF'
export PATH=/usr/bin:/usr/sbin:/bin:/sbin
export PS1='\[\033[1;36m\]lfs\[\033[0m\]:\[\033[1;34m\]\w\[\033[0m\]\$ '
export TERM=xterm-256color
export LANG=C
export HOME=/root
export SSL_CERT_FILE=/etc/ssl/cacert.pem
export CURL_CA_BUNDLE=/etc/ssl/cacert.pem
cd /root
if [ -f /etc/lfs-welcome.sh ]; then
  source /etc/lfs-welcome.sh
fi
PROFILE_EOF

    # --- /root/.bashrc ---
    cat > "${LFS_MNT}/root/.bashrc" << 'BASHRC_EOF'
export PS1='\[\033[1;36m\]lfs\[\033[0m\]:\[\033[1;34m\]\w\[\033[0m\]\$ '
export PATH=/usr/bin:/usr/sbin:/bin:/sbin
export TERM=xterm-256color
export SSL_CERT_FILE=/etc/ssl/cacert.pem
export CURL_CA_BUNDLE=/etc/ssl/cacert.pem
alias ll='ls -la --color=auto'
alias la='ls -A --color=auto'
alias l='ls -CF --color=auto'
alias cls='clear'
BASHRC_EOF

    # --- help command ---
    cat > "${LFS_MNT}/usr/bin/help" << 'HELP_EOF'
#!/bin/bash
echo ''
echo -e '\033[1;36m  Available Commands:\033[0m'
echo -e '\033[1;33m  ─────────────────────────────\033[0m'
echo -e '  \033[1;32mls\033[0m         List directory contents'
echo -e '  \033[1;32mcat\033[0m        Display file contents'
echo -e '  \033[1;32mgcc\033[0m        GNU C Compiler 13.2.0'
echo -e '  \033[1;32mmake\033[0m       Build automation tool'
echo -e '  \033[1;32mbash\033[0m       GNU Bourne Again Shell'
echo -e '  \033[1;32mgrep\033[0m       Search text patterns'
echo -e '  \033[1;32mfind\033[0m       Search for files'
echo -e '  \033[1;32msed\033[0m        Stream editor'
echo -e '  \033[1;32mgawk\033[0m       Pattern scanning tool'
echo -e '  \033[1;32mtar\033[0m        Archive utility'
echo -e '  \033[1;32mgzip\033[0m       Compression utility'
echo -e '  \033[1;32mpatch\033[0m      Apply patches to files'
echo -e '  \033[1;32mdiff\033[0m       Compare files'
echo -e '  \033[1;32mxz\033[0m         XZ compression'
echo ''
echo -e '  \033[1;33mSystem Info:\033[0m'
echo -e '  \033[1;32muname -a\033[0m   System information'
echo -e '  \033[1;32mcat /etc/lfs-release\033[0m  LFS version info'
echo ''
HELP_EOF
    chmod +x "${LFS_MNT}/usr/bin/help"
    
    # --- /etc/lfs-release (build metadata) ---
    cat > "${LFS_MNT}/etc/lfs-release" << RELEASE_EOF
LFS_VERSION=12.0
BUILD_DATE=$(date +%Y-%m-%d)
BUILD_ID=${BUILD_ID}
BUILDER=Google Cloud Run (8 vCPU, 32 GB RAM)
PIPELINE=Sams LFS Automated Builder
KERNEL=6.4.12
GCC=13.2.0
RELEASE_EOF
    
    log_info "  Welcome banner, prompt, and help command installed"
    
    # ========================================================================
    # Optional Layer: Bootable ISO — built from the CLEAN system (base +
    # minimum tools, BEFORE practice targets go in).
    # ENABLE_ISO_BUILD=true (default ON — this is the June TODO fix)
    # ========================================================================
    if [ "${ENABLE_ISO_BUILD:-true}" = "true" ]; then
        if [ -f "${SCRIPT_DIR}/lfs-bootable-iso.sh" ]; then
            log_info "Building bootable ISO (Linux kernel + RAM rootfs + isolinux)..."
            write_firestore_log "iso" "started" "Building bootable ISO (kernel 6.4.12)" || true
            if bash "${SCRIPT_DIR}/lfs-bootable-iso.sh"; then
                log_info "Bootable ISO completed"
                write_firestore_log "iso" "completed" "Bootable ISO created successfully" || true
            else
                # NON-FATAL by design: ISO is an extra artifact; the tar.gz system
                # remains the primary deliverable (back-compat with build #1).
                log_error "Bootable ISO had failures - SHIPPING SYSTEM ANYWAY (non-fatal)"
                write_firestore_log "iso" "warning" "ISO build had failures; tar.gz still ships" || true
            fi
        else
            log_warn "lfs-bootable-iso.sh not found - skipping ISO"
        fi
    fi
    
    # ========================================================================
    # Snapshot 1: lfs-system.tar.gz — base system + minimum tools (CLEAN,
    # before any practice targets). This is the "normal" tarball with its
    # real size recorded in the manifest.
    # ========================================================================
    if ! create_output_archive "lfs-system"; then
        log_error "lfs-system archive failed - continuing (upload stage will retry)"
        write_firestore_log "package" "warning" "lfs-system snapshot failed" || true
    fi
    
    # ========================================================================
    # Optional Layer: Practice targets (vulnbox) — STRICTLY opt-in.
    # ENABLE_VULNBOX=true + VULNBOX_PACKAGES=juice-shop[,dvwa][,webgoat]
    # ========================================================================
    vulnbox_ran=false
    if [ "${ENABLE_VULNBOX:-false}" = "true" ]; then
        if [ -f "${SCRIPT_DIR}/lfs-vulnbox.sh" ]; then
            log_info "Optional layer: practice targets (${VULNBOX_PACKAGES:-default})"
            write_firestore_log "vulnbox" "started" "Installing practice targets: ${VULNBOX_PACKAGES:-none}" || true
            if bash "${SCRIPT_DIR}/lfs-vulnbox.sh"; then
                vulnbox_ran=true
                write_firestore_log "vulnbox" "completed" "Vulnbox layer done" || true
            else
                log_warn "vulnbox layer had failures - continuing build (non-fatal)"
                vulnbox_ran=true  # partial installs still useful; snapshot again
                write_firestore_log "vulnbox" "warning" "Vulnbox layer had partial failures" || true
            fi
        else
            log_warn "lfs-vulnbox.sh not found - skipping practice targets"
        fi
    fi
    
    # ========================================================================
    # Snapshot 2: vuln-labs.tar.gz — clean system + practice targets
    # (only when the labs layer was enabled).
    # ========================================================================
    if [ "$vulnbox_ran" = "true" ] && [ -f "${OUTPUT_DIR}/archive-path.txt" ]; then
        if ! create_output_archive "vuln-labs"; then
            log_error "vuln-labs archive failed - shipping lfs-system only (non-fatal)"
            write_firestore_log "package" "warning" "vuln-labs snapshot failed" || true
        fi
    fi
    
    log_info "Chapter 7 completed successfully"
    write_firestore_log "chapter7" "completed" "Chapter 7: System configuration completed"
    
    return 0
}

# ============================================================================
# Archiving & Upload Functions
# ============================================================================

create_output_archive() {
    local TAG="${1:-lfs-system}"
    log_section "Creating Output Archive (${TAG})"
    
    log_info "Creating output archive (${TAG})..."
    
    local archive_name="${TAG}-${BUILD_ID}.tar.gz"
    local archive_path="${OUTPUT_DIR}/${archive_name}"
    
    # Create build metadata (once)
    if [ ! -f "${OUTPUT_DIR}/build-metadata-${BUILD_ID}.txt" ]; then
    {
        echo "LFS Build Metadata"
        echo "Build ID: $BUILD_ID"
        echo "LFS Version: $LFS_VERSION"
        echo "Build Date: $(date)"
        echo "Host: $(hostname)"
        echo "Build Type: ${ENABLE_FULL_BUILD:-false}"
    } > "${OUTPUT_DIR}/build-metadata-${BUILD_ID}.txt"
    fi
    
    # ========================================================================
    # ALWAYS CREATE REAL BUILD - NO MORE PLACEHOLDERS!
    # ========================================================================
    ENABLE_FULL_BUILD="${ENABLE_FULL_BUILD:-true}"
    
    if [ "${ENABLE_FULL_BUILD}" = "true" ] && [ -d "${LFS_MNT}" ]; then
        log_info "📦 Creating REAL LFS system archive (NOT placeholder!)"
        log_info "⏱️  This may take 10-30 minutes depending on system size"
        log_info "📊 Expected size: 500 MB - 2 GB"
        
        cd "${LFS_MNT}"
        
        # Create the real LFS system archive
        tar czf "$archive_path" \
            --exclude='./sources' \
            --exclude='./tools/share/doc' \
            --exclude='./tools/share/man' \
            --exclude='*.a' \
            . || {
            log_error "Failed to create real LFS archive"
            return 1
        }
        
        local archive_size=$(du -h "$archive_path" | cut -f1)
        log_info "✅ Archive ${TAG} created: $archive_size"
        log_info "   Location: $archive_path"
        
        # Verify it's actually a real build (> 100MB)
        local archive_size_bytes=$(stat -f%z "$archive_path" 2>/dev/null || stat -c%s "$archive_path" 2>/dev/null || echo 0)
        if [ "$archive_size_bytes" -lt 104857600 ]; then
            log_error "❌ Archive is too small ($archive_size) - expected > 100 MB!"
            log_error "This might be a placeholder build!"
            return 1
        fi
        
        # Also copy metadata
        cp "${OUTPUT_DIR}/build-metadata-${BUILD_ID}.txt" "${LFS_MNT}/"
        
        # Store archive path for upload (legacy name for lfs-system tag;
        # suffixed path file for the labs snapshot)
        if [ "$TAG" = "lfs-system" ]; then
            echo "$archive_path" > "${OUTPUT_DIR}/archive-path.txt"
        else
            echo "$archive_path" > "${OUTPUT_DIR}/archive-path-${TAG}.txt"
        fi
        
        log_info "✅ ${TAG} archive ready for upload!"
        return 0
        
    else
        log_error "❌ NO PLACEHOLDER ARCHIVES ALLOWED!"
        log_error "LFS directory not found: ${LFS_MNT}"
        log_error "Cannot create archive without real build"
        return 1
    fi
}

upload_to_gcs() {
    log_section "Uploading Output to Google Cloud Storage"
    
    # Set default GCS bucket name if not provided
    : "${GCS_BUCKET_NAME:=alfs-bd1e0-builds}"
    
    log_info "Using GCS bucket: gs://${GCS_BUCKET_NAME}"
    
    if [ -z "$GCS_BUCKET_NAME" ]; then
        log_warn "GCS_BUCKET_NAME not set, skipping upload"
        return 0
    fi
    
    if [ ! -f "${OUTPUT_DIR}/archive-path.txt" ]; then
        log_error "Archive path file not found"
        return 1
    fi
    
    local archive_path=$(cat "${OUTPUT_DIR}/archive-path.txt")
    local archive_name=$(basename "$archive_path")
    
    if [ ! -f "$archive_path" ]; then
        log_error "Archive file not found: $archive_path"
        return 1
    fi
    
    log_info "Uploading archive(s) to GCS..."
    log_info "  Bucket: $GCS_BUCKET_NAME"
    
    # Check if gsutil is available
    if ! command -v gsutil &> /dev/null; then
        log_error "gsutil command not found. Cannot upload to GCS."
        log_warn "Please ensure Google Cloud SDK is installed"
        return 1
    fi
    
    # Upload to GCS
    local gcs_build_path="gs://${GCS_BUCKET_NAME}/${BUILD_ID}"
    
    log_info "Uploading build artifact..."
    if gsutil cp "$archive_path" "${gcs_build_path}/lfs-system.tar.gz"; then
        log_info "Successfully uploaded build: ${gcs_build_path}/lfs-system.tar.gz"
    else
        log_error "Failed to upload build artifact"
        write_firestore_log "upload" "failed" "Failed to upload build to GCS"
        return 1
    fi
    
    # ── Vuln-labs snapshot (second tarball; ships only when the labs layer ran) ──
    local labs_path="" labs_size="" labs_size_bytes=""
    if [ -f "${OUTPUT_DIR}/archive-path-vuln-labs.txt" ]; then
        labs_path=$(cat "${OUTPUT_DIR}/archive-path-vuln-labs.txt")
        if [ -f "$labs_path" ]; then
            labs_size="$(du -h "$labs_path" | cut -f1)"
            labs_size_bytes="$(stat -c%s "$labs_path" 2>/dev/null || echo unknown)"
            log_info "Uploading practice-targets archive (${labs_size})..."
            if gsutil cp "$labs_path" "${gcs_build_path}/vuln-labs.tar.gz"; then
                log_info "Successfully uploaded: ${gcs_build_path}/vuln-labs.tar.gz"
            else
                log_warn "Failed to upload vuln-labs tarball (non-critical; lfs-system already safe)"
            fi
        else
            log_warn "Labs archive missing despite path file: $labs_path"
        fi
    fi
    
    # Upload build log
    log_info "Uploading build log..."
    if [ -f "$LOG_FILE" ]; then
        if gsutil cp "$LOG_FILE" "${gcs_build_path}/build.log"; then
            log_info "Successfully uploaded log: ${gcs_build_path}/build.log"
        else
            log_warn "Failed to upload build log (non-critical)"
        fi
    fi
    
    # Upload bootable ISO (when ENABLE_ISO_BUILD produced one)
    local iso_file
    for iso_file in "${OUTPUT_DIR}"/lfs-bootable-*.iso; do
        if [ -s "$iso_file" ]; then
            log_info "Uploading ISO: $(basename "$iso_file")..."
            if gsutil cp "$iso_file" "${gcs_build_path}/$(basename "$iso_file")"; then
                log_info "Successfully uploaded ISO: ${gcs_build_path}/$(basename "$iso_file")"
            else
                log_warn "Failed to upload ISO (non-critical)"
            fi
        fi
    done
    
    # Create and upload manifest
    log_info "Creating build manifest..."
    local manifest_file="${OUTPUT_DIR}/manifest.json"
    local sys_size_bytes="$(stat -c%s "$archive_path" 2>/dev/null || echo unknown)"
    # Labs artifact line pre-built OUTSIDE the heredoc: quote-removal inside
    # ${var:+...} expansions strips embedded quotes and produced invalid JSON.
    local labs_json=""
    if [ -n "$labs_path" ] && [ -f "$labs_path" ]; then
        labs_json=$(printf ',\n    { "file": "vuln-labs.tar.gz", "sizeBytes": %s, "description": "Same system + practice targets (%s)" }' \
            "$( [ -f "$labs_path" ] && stat -c%s "$labs_path" 2>/dev/null || echo unknown )" \
            "${VULNBOX_PACKAGES:-none}")
    fi
    cat > "$manifest_file" << EOF
{
  "buildId": "${BUILD_ID}",
  "lfsVersion": "${LFS_VERSION}",
  "buildDate": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "archiveName": "lfs-system.tar.gz",
  "archiveSize": "${sys_size_bytes}",
  "artifacts": [
    { "file": "lfs-system.tar.gz", "sizeBytes": ${sys_size_bytes}, "description": "Base LFS system + minimum tools (git, curl, ssh, ping, ifconfig)" }${labs_json}
  ],
  "practiceTargets": "${VULNBOX_PACKAGES:-none}",
  "vulnboxEnabled": "${ENABLE_VULNBOX:-false}",
  "buildDuration": "$(($(date +%s) - $(date -d "$BUILD_START_TIME" +%s 2>/dev/null || echo 0)))s",
  "errors": ${ERRORS_COUNT},
  "warnings": ${WARNINGS_COUNT}
}
EOF
    
    if gsutil cp "$manifest_file" "${gcs_build_path}/manifest.json"; then
        log_info "Successfully uploaded manifest: ${gcs_build_path}/manifest.json"
    else
        log_warn "Failed to upload manifest (non-critical)"
    fi
    
    write_firestore_log "upload" "completed" "Successfully uploaded build to GCS"
    log_info "All artifacts uploaded successfully"
    log_info "Build available at: ${gcs_build_path}/"
    
    return 0
}

# ============================================================================
# Summary & Cleanup Functions
# ============================================================================

print_summary() {
    log_section "Build Summary"
    
    local build_duration=0
    if [ -n "$BUILD_START_TIME" ] && [ -n "$BUILD_END_TIME" ]; then
        build_duration=$(($(date -d "$BUILD_END_TIME" +%s) - $(date -d "$BUILD_START_TIME" +%s)))
    fi
    
    {
        echo "=========================================="
        echo "Build Summary"
        echo "=========================================="
        echo "Build ID:          $BUILD_ID"
        echo "LFS Version:       $LFS_VERSION"
        echo "Project ID:        ${PROJECT_ID:-N/A}"
        echo "Start Time:        $BUILD_START_TIME"
        echo "End Time:          $BUILD_END_TIME"
        echo "Duration:          ${build_duration}s"
        echo "Total Errors:      $ERRORS_COUNT"
        echo "Total Warnings:    $WARNINGS_COUNT"
        echo "=========================================="
    } | tee -a "$LOG_FILE"
}

cleanup() {
    log_section "Cleanup"
    
    log_info "Performing cleanup..."
    
    # Clean up temporary files (optional)
    # rm -rf "$LFS_SRC"/*.tar.* 2>/dev/null || true
    
    log_info "Cleanup completed"
}

# ============================================================================
# Error Handling
# ============================================================================

error_handler() {
    local line_no=$1
    log_error "Script failed at line $line_no"
    
    update_build_status "error" "Build failed at line $line_no" || true
    write_firestore_log "build" "error" "Build process failed" || true
    
    print_summary
    
    exit 1
}

# ============================================================================
# Main Execution
# ============================================================================

main() {
    trap 'error_handler ${LINENO}' ERR
    
    log_section "LFS Automated Builder - Main"
    log_info "Build script started"
    log_info "LFS Version: $LFS_VERSION"
    log_info "MAKEFLAGS: $MAKEFLAGS"
    
    # Initialization
    init_directories || exit 1
    parse_config || exit 1
    verify_firebase || exit 1
    verify_build_tools || exit 1
    
    # Update build status to building (non-critical, don't fail if it fails)
    update_build_status "building" || true
    write_firestore_log "build" "started" "Build process started" || true
    
    # Execute build stages
    if ! chapter_5_toolchain; then
        log_error "Chapter 5 failed"
        update_build_status "error" "Chapter 5 failed" || true
        exit 1
    fi
    
    if ! chapter_6_chroot; then
        log_error "Chapter 6 failed"
        update_build_status "error" "Chapter 6 failed" || true
        exit 1
    fi
    
    if ! chapter_7_bootloader; then
        log_warn "Chapter 7 encountered issues but continuing"
    fi
    
    # Post-build steps — packaging happens INSIDE chapter 7 in two snapshots
    # (clean "lfs-system", then "vuln-labs" when the labs layer is enabled).
    # Fallback: if the in-chapter snapshot never landed, package once here.
    if [ ! -f "${OUTPUT_DIR}/archive-path.txt" ]; then
        if ! create_output_archive "lfs-system"; then
            log_error "Failed to create output archive"
            update_build_status "error" "Failed to create archive" || true
            exit 1
        fi
    fi
    
    if ! upload_to_gcs; then
        log_warn "GCS upload failed, but build was successful"
    fi
    
    # Finalization
    cleanup
    
    # Update final status
    update_build_status "completed" || true
    write_firestore_log "build" "completed" "Build process completed successfully" || true
    
    print_summary
    
    # Mark health check
    touch /tmp/healthy
    
    log_info "Build script completed successfully"
    return 0
}

# ============================================================================
# Script Entry Point
# ============================================================================

# Show help
show_help() {
    cat << EOF
LFS Automated Builder - Main Build Script

Usage: $0 [OPTIONS]

Options:
    -h, --help          Show this help message
    -d, --debug         Enable debug logging
    -v, --version       Show version

Environment Variables:
    LFS_CONFIG_JSON     JSON configuration string (required)
    BUILD_ID            Build identifier (extracted from config)
    PROJECT_ID          Google Cloud Project ID
    GCS_BUCKET_NAME     GCS bucket for output upload
    GOOGLE_APPLICATION_CREDENTIALS  Path to service account JSON
    LFS_VERSION         LFS version (default: 12.0)
    MAKEFLAGS           Make flags (default: -j{nproc})
    LOG_DIR             Log directory (default: ./logs)
    OUTPUT_DIR          Output directory (default: ./output)
    LFS_SRC             Sources directory (default: ./sources)
    LFS_MNT             Mount/root directory (default: ./lfs)
    DEBUG               Enable debug output (0 or 1)

Example:
    export LFS_CONFIG_JSON='{"buildId":"build123","lfsVersion":"12.0"}'
    $0

EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            show_help
            exit 0
            ;;
        -d|--debug)
            DEBUG=1
            log_info "Debug mode enabled"
            shift
            ;;
        -v|--version)
            echo "LFS Build Script v1.0.0"
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Run main function (LFS_CONFIG_JSON is optional - will auto-generate BUILD_ID)
main "$@"

# If build succeeded, package outputs for distribution
if [ $? -eq 0 ]; then
    echo ""
    echo "=================================================="
    echo "  PACKAGING BUILD OUTPUTS"
    echo "=================================================="
    
    # Call packaging script (create_output_archive cds into $LFS_MNT, so a
    # relative ./ lookup fails — resolve against the script's own directory).
    if [ -f "/app/package-lfs-outputs.sh" ]; then
        bash /app/package-lfs-outputs.sh || echo "Warning: packaging failed (non-fatal) - system archive still ships"
    elif [ -f "${SCRIPT_DIR}/package-lfs-outputs.sh" ]; then
        bash "${SCRIPT_DIR}/package-lfs-outputs.sh" || echo "Warning: packaging failed (non-fatal) - system archive still ships"
    else
        echo "⚠️ Warning: package-lfs-outputs.sh not found, skipping packaging"
    fi
fi

exit $?
