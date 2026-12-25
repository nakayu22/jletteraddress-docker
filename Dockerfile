# LaTeX environment for Japanese letter address
FROM texlive/texlive:latest

# Install Japanese fonts and additional packages
RUN apt-get update && \
    apt-get install -y \
    fonts-noto-cjk \
    fonts-noto-cjk-extra \
    fonts-kouzan-mouhitsu \
    fonts-klee \
    && rm -rf /var/lib/apt/lists/*

# Let TeX find the fonts installed above
ENV OSFONTDIR=/usr/share/fonts

# Set working directory
WORKDIR /workdir

# Default command
CMD ["bash"]

