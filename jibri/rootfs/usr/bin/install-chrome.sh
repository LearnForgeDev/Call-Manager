#!/bin/bash

set -o pipefail -xeu

dpkgArch="$(dpkg --print-architecture)"

if [ "${USE_CHROMIUM}" = 1 -o "${dpkgArch##*-}" = "arm64" ]; then
    echo "Using Debian's Chromium"
    apt-dpkg-wrap apt-get install -y chromium chromium-driver chromium-sandbox
    chromium --version
else
    if [ "$CHROME_RELEASE" = "latest" ]; then
        CHROME_RELEASE="$(curl -4fsSL https://googlechromelabs.github.io/chrome-for-testing/LATEST_RELEASE_STABLE)"
    fi

    apt-dpkg-wrap apt-get install -y libgtk-3-0
    release_url="https://storage.googleapis.com/chrome-for-testing-public/$CHROME_RELEASE/linux64"
    curl -4fsSL "$release_url/chrome-linux64.zip" -o /tmp/chrome.zip
    unzip -q /tmp/chrome.zip -d /opt
    ln -s /opt/chrome-linux64/chrome /usr/bin/google-chrome
    google-chrome --version

    curl -4fsSL "$release_url/chromedriver-linux64.zip" -o /tmp/chromedriver.zip
    unzip -qj /tmp/chromedriver.zip chromedriver-linux64/chromedriver -d /usr/bin
    chmod +x /usr/bin/chromedriver
    rm -f /tmp/chrome.zip /tmp/chromedriver.zip
fi

chromedriver --version
