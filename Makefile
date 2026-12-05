.PHONY: help test package install upgrade clean

PYTHON ?= python3
NODE ?= node

help:
	@echo "make test       Run Node event-logic and Python package tests"
	@echo "make package    Build the .plasmoid into dist/"
	@echo "make install    Install the package for the first time"
	@echo "make upgrade    Upgrade the already-installed package"
	@echo "make clean      Remove generated packages"

test:
	$(NODE) --test tests/*.test.mjs
	$(PYTHON) -m unittest discover -s tests -p 'test_*.py' -v

package:
	$(PYTHON) scripts/build.py

install:
	./scripts/install.sh install

upgrade:
	./scripts/install.sh upgrade

clean:
	rm -rf dist
