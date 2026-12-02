-include .env
export

.PHONY: scrape upload

scrape:
	uv run scrap_entry_point.py $(ARGS)

upload:
	uv run upload_entry_point.py
