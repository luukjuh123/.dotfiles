.PHONY: help install dev universe k8s node all check test link

help:
	@echo 'Dotfiles targets:'
	@echo '  make install   - core: zsh, p10k, symlinks, fonts, apt basics, Claude CLI'
	@echo '  make dev       - core + development toolchain (docker, node, uv, rust, ...)'
	@echo '  make universe  - clone ~/universe and its galaxies (after dev + gh auth login)'
	@echo '  make k8s       - core + kubernetes client toolchain (kubectl, helm, kubectx, k9s, krew)'
	@echo '  make node      - tailscale + join this VM to a k3s cluster as an agent'
	@echo '                   (needs TS_AUTHKEY, K3S_URL, K3S_TOKEN env vars — see readme.md)'
	@echo '  make all       - core + dev + k8s'
	@echo '  make check     - verify core + dev, changes nothing'
	@echo '  make test      - run the installer on a fresh Ubuntu container (needs docker)'
	@echo '  make link      - only refresh dotfile symlinks (no apt)'

install:
	bash ./setup.sh core

dev universe k8s node all check:
	bash ./setup.sh $@

test:
	bash ./test/container.sh

link:
	@ln -sfn $(CURDIR)/zsh/.zshrc    $$HOME/.zshrc
	@ln -sfn $(CURDIR)/zsh/.p10k.zsh $$HOME/.p10k.zsh
	@mkdir -p $$HOME/.config
	@ln -sfn $(CURDIR)/nvim          $$HOME/.config/nvim
	@echo 'Symlinks refreshed.'
