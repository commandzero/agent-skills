# Retrieving reference URLs

For HTML reference pages, use [Jina Reader](https://jina.ai/reader/) to retrieve Markdown by prepending `https://r.jina.ai/` to the complete source URL, including its scheme.

```text
https://r.jina.ai/https://example.com/article/
```

1. Check the local reference first. If the user has supplied or pasted the content, use that copy and preserve their edits.
2. Retrieve missing content through the prefixed URL. Treat Reader as a conversion service; applicable access and reproduction limits still apply.
3. Inspect the response for errors, truncation, and missing sections. Check headings, code blocks, links, images, and footnotes against the source before replacing an existing copy. Report incomplete extraction instead of marking the import complete.
4. Keep the original URL as the canonical `resource` and source attribution. Separate Reader's response wrapper from the article body, retaining author, publication date, and license information when present. Follow the skill's metadata, preservation, index, and validation rules.
