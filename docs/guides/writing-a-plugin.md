# Writing a plugin

Plugins are the same format LNReader uses, so anything here also works in LNReader, and vice versa.

## How plugins work

- A plugin is one JavaScript file: a class with a few async methods, written in TypeScript in the [lnreader-plugins](https://github.com/LNReader/lnreader-plugins) repo and compiled to JS.
- A **repository** is a `plugins.min.json` index listing plugins (id, name, version, URL of the JS, icon). The app downloads the JS and runs it in its sandboxed JS engine (see [plugin host](../architecture/plugin-host.md)).
- Plugins fetch pages with `fetchApi`, which goes through the app's HTTP client (cookies, Cloudflare clearance, captured logins), parse them with `cheerio` (jQuery-style selectors), and return plain JSON.

| Method | Returns |
|---|---|
| `popularNovels(page, { showLatestNovels, filters })` | novels for the browse screen: `{ name, path, cover }[]` |
| `searchNovels(term, page)` | the same, for a search |
| `parseNovel(path)` | details plus the chapter list: `{ name, cover, summary, author, status, genres, chapters: { name, path, chapterNumber?, releaseTime? }[] }` |
| `parseChapter(path)` | the chapter's HTML (the app cleans it before display) |
| optional: `parsePage`, `resolveUrl`, `filters`, `pluginSettings` | paged chapter lists, custom URLs, browse filters, user settings |

Many sites run the same WordPress themes, so the repo has **multi-source templates**. Adding a site that uses one is a JSON entry, not code. Madara covers 76 sites, LightNovelWP 36, ReadNovelFull 8 (including AllNovelFull).

## A plugin for one novel on one site

For a simple HTML site this is about 40–80 lines. Skeleton (TypeScript, LNReader plugin conventions):

```ts
import { load } from 'cheerio';
import { fetchApi } from '@libs/fetch';
import { Plugin } from '@/types/plugin';
import { NovelStatus } from '@libs/novelStatus';

class MyNovelSite implements Plugin.PluginBase {
  id = 'mytranslator.mynovel';
  name = 'My Novel (MyTranslator)';
  site = 'https://mytranslator.example/';
  version = '1.0.0';
  icon = 'src/en/mytranslator/icon.png';

  // A single-novel site: "popular" is just that novel.
  async popularNovels(): Promise<Plugin.NovelItem[]> {
    return [{ name: 'My Novel', path: 'novel/my-novel/', cover: this.site + 'cover.jpg' }];
  }

  async searchNovels(term: string): Promise<Plugin.NovelItem[]> {
    return (await this.popularNovels()).filter(n => n.name.toLowerCase().includes(term.toLowerCase()));
  }

  async parseNovel(path: string): Promise<Plugin.SourceNovel> {
    const $ = load(await (await fetchApi(this.site + path)).text());
    return {
      path,
      name: $('h1.entry-title').text().trim(),
      cover: $('.cover img').attr('src'),
      summary: $('.synopsis').text().trim(),
      status: NovelStatus.Ongoing,
      chapters: $('.chapter-list a').map((i, a) => ({
        name: $(a).text().trim(),
        path: $(a).attr('href')!.replace(this.site, ''),
        chapterNumber: i + 1,
      })).get(),
    };
  }

  async parseChapter(path: string): Promise<string> {
    const $ = load(await (await fetchApi(this.site + path)).text());
    $('.chapter-content .ads, .chapter-content script').remove();
    return $('.chapter-content').html() ?? '';
  }
}

export default new MyNovelSite();
```

What makes a site harder:
- **Content loaded by JavaScript:** usually easier in practice. Find the site's JSON API in the browser's network tab and call it directly (as the Wuxia World plugin does).
- **Cloudflare:** handled by the app. You pass the challenge once in the in-app browser and requests reuse the clearance.
- **Login:** handled by session mirroring (log in through the in-app browser).
- **Anti-scraping tricks** (scrambled text, text drawn as images, per-request tokens): case by case, sometimes not worth it.

## Distributing your own

A repository is static files over HTTPS: no server code, database or CORS headers (the app isn't a browser).

```
/lnreader/
  index.json                 # one repository = one index file; add its URL in the app
  testing.json               # another repository, if wanted
  plugins/site.novel.js      # one plain-JS file per plugin
```

The index is a JSON array of `{ id, name, version, url, site?, lang?, iconUrl? }`. `id` and `version` must equal the plugin file's; bump `version` in both to publish an update (the app offers Update when the index differs from what's installed). `url` is the absolute URL of the `.js`. Serve the index with `Cache-Control: no-cache` so updates show at once. Ids must be unique across all repositories added to the app.

The plugin file is plain JavaScript evaluated with `require` (no `import`/`export`): it sets `exports.default` to the plugin object. `fetchApi` behaves like `fetch` (`res.ok`, `res.status`, `text()`, `json()`; redirects followed).

A worked example, tested against its live site through the app's plugin runtime (Nov 11 2026): [examples/tseirp.watermagician.js](examples/tseirp.watermagician.js), a single-novel WordPress site with a collapsible table of contents, chapters split into parts, extras and a spoiler section to skip. Its index entry: [examples/index.example.json](examples/index.example.json).

LNReader's own repo builds TypeScript plugins to JS and has a browser test page; the compatibility suite in `packages/plugin_host/test/compat` can record and replay a plugin against its site.

## Idea: a no-code plugin

One LNReader-compatible plugin whose `pluginSettings` take a site URL and a few CSS selectors (chapter-list links, chapter content, title). It would cover simple single-novel sites without writing code.
