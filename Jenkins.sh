#!/bin/bash
set -e
set -x

# Jenkins Installation Script - Using proven manual steps from Jenkins documentation
# Exit on error, print all commands for debugging

LOG_FILE="/var/log/jenkins-install.log"

log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Initialize log
sudo touch "$LOG_FILE"
sudo chmod 666 "$LOG_FILE"
log_message "Starting Jenkins installation..."

# Step 1: Update package index
log_message "Step 1: Updating apt package index..."
sudo apt update >> "$LOG_FILE" 2>&1
log_message "apt update completed"

# Step 2: Install dependencies (fontconfig and Java)
log_message "Step 2: Installing fontconfig and openjdk-21-jre..."
sudo apt install -y fontconfig openjdk-21-jre >> "$LOG_FILE" 2>&1
log_message "Dependencies installed successfully"

# Step 3: Verify Java installation
log_message "Step 3: Verifying Java installation..."
java -version >> "$LOG_FILE" 2>&1
log_message "Java installation verified"

# Step 4: Create keyring directory
log_message "Step 4: Creating /etc/apt/keyrings directory..."
sudo mkdir -p /etc/apt/keyrings
log_message "Keyring directory created"

# Step 5: Download Jenkins GPG key using wget (proven method)
log_message "Step 5: Downloading Jenkins GPG key..."
sudo wget -O /etc/apt/keyrings/jenkins-keyring.asc \
  https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key >> "$LOG_FILE" 2>&1
log_message "Jenkins GPG key downloaded successfully"

# Step 6: Add Jenkins repository
log_message "Step 6: Adding Jenkins repository to apt sources..."
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" | \
  sudo tee /etc/apt/sources.list.d/jenkins.list > /dev/null
log_message "Jenkins repository added"

# Step 7: Update package index again to include Jenkins repo
log_message "Step 7: Updating apt package index with Jenkins repository..."
sudo apt update >> "$LOG_FILE" 2>&1
log_message "apt update completed with Jenkins repository"

# Step 8: Install Jenkins
log_message "Step 8: Installing Jenkins..."
sudo apt install -y jenkins >> "$LOG_FILE" 2>&1
log_message "Jenkins installed successfully"

# Step 9: Enable Jenkins to start on boot
log_message "Step 9: Enabling Jenkins service to start on boot..."
sudo systemctl enable jenkins >> "$LOG_FILE" 2>&1
log_message "Jenkins service enabled"

# Step 10: Start Jenkins service
log_message "Step 10: Starting Jenkins service..."
sudo systemctl start jenkins >> "$LOG_FILE" 2>&1
log_message "Jenkins service started"

# Step 11: Verify Jenkins is running
log_message "Step 11: Verifying Jenkins service is running..."
sleep 5
if sudo systemctl is-active --quiet jenkins; then
    log_message "Jenkins is running successfully"
    sudo systemctl status jenkins >> "$LOG_FILE" 2>&1
else
    log_message "ERROR: Jenkins failed to start"
    sudo systemctl status jenkins >> "$LOG_FILE" 2>&1
    exit 1
fi

# Step 12: Wait for initial setup and retrieve admin password
log_message "Step 12: Waiting for Jenkins initial setup..."
sleep 15
if [ -f /var/lib/jenkins/secrets/initialAdminPassword ]; then
    ADMIN_PASSWORD=$(sudo cat /var/lib/jenkins/secrets/initialAdminPassword)
    log_message "Jenkins initial setup completed successfully"
    log_message "Initial admin password retrieved"
else
    log_message "Initial admin password not yet available (Jenkins may still be initializing)"
fi

log_message "============================================"
log_message "Jenkins installation completed successfully!"
log_message "============================================"
log_message "Jenkins is accessible at: http://$(hostname -I | awk '{print $1}'):8080"
log_message "Initial admin password location: /var/lib/jenkins/secrets/initialAdminPassword"
log_message "Installation log: $LOG_FILE"
log_message "============================================"
