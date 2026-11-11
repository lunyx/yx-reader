// Water Magician, translated by Tseirp Translations: a single-novel source.
// LNReader plugin format (plain JS): works in yx reader and in LNReader.
const { load } = require('cheerio');
const { fetchApi } = require('@libs/fetch');
const { NovelStatus } = require('@libs/novelStatus');

const SITE = 'https://www.tseirptranslations.com/';
const NOVEL = { name: 'Water Magician', path: 'water-magician', cover: SITE + 'wp-content/uploads/2021/01/Vol1.jpg' };

/** Site-relative path of a link on this site ("2021/02/wm-v1c0001.html", "wm-v2c0379"), or null. */
function pathOf(href) {
  const m = /^https?:\/\/(?:www\.)?tseirptranslations\.com\/(.+?)\/?$/.exec(href || '');
  return m ? m[1] : null;
}

async function page(path) {
  const res = await fetchApi(SITE + path);
  if (!res.ok) throw new Error('Could not reach the site (' + res.status + '). Try opening it in the browser.');
  return load(await res.text());
}

/** The text of the paragraph starting with "<label>:", without the label. */
function field($, root, label) {
  let out;
  root.find('p').each((_, p) => {
    const t = $(p).text().trim();
    if (out === undefined && t.toLowerCase().startsWith(label.toLowerCase() + ':')) out = t.slice(label.length + 1).trim();
  });
  return out;
}

exports.default = {
  id: 'tseirp.watermagician',
  name: 'Water Magician (Tseirp)',
  site: SITE,
  version: '1.0.0',
  lang: 'English',

  // One novel: browsing shows just it, and search finds it by its title.
  async popularNovels(pageNo) {
    return pageNo > 1 ? [] : [NOVEL];
  },

  async searchNovels(term, pageNo) {
    if (pageNo > 1) return [];
    const words = term.toLowerCase().split(/\s+/).filter(Boolean);
    return words.every((w) => NOVEL.name.toLowerCase().includes(w)) ? [NOVEL] : [];
  },

  async parseNovel(path) {
    const $ = await page(path);
    const content = $('.post-content').first();

    // The synopsis: from "This is the story" up to the first "*" note (Discord, EPUBs, ...).
    const summary = [];
    let inSummary = false;
    content.find('p').each((_, p) => {
      const t = $(p).text().replace(/ /g, ' ').trim();
      if (t.startsWith('This is the story')) inSummary = true;
      if (inSummary && (t.startsWith('*') || $(p).closest('.collapseomatic_content').length)) inSummary = false;
      if (inSummary && t) summary.push(t);
    });

    // The table of contents: every chapter link on the page, in order. Sections
    // are collapsible except the newest; the "Upcoming Chapters/Arcs" section
    // is skipped (spoilers, not chapters).
    const skip = new Set();
    content.find('.collapseomatic').each((_, header) => {
      if (/upcoming/i.test($(header).attr('title') || $(header).text())) {
        $('#target-' + $(header).attr('id')).find('a').each((__, a) => skip.add(a));
      }
    });
    const chapters = [];
    const seen = new Set();
    content.find('a').each((_, a) => {
      const chapterPath = pathOf($(a).attr('href'));
      // Chapter pages only (not glossaries, credits or this page).
      if (skip.has(a) || !chapterPath || !/(^|\/)wm-/.test(chapterPath) || seen.has(chapterPath)) return;
      const text = $(a).text().replace(/\s+/g, ' ').trim();
      if (/glossary/i.test(text)) return; // reference pages, not chapters
      seen.add(chapterPath);
      let name = text;
      let number;
      if (/^chapter\b/i.test(text)) {
        const n = /^chapter\s+(\d+(?:\.\d+)?)/i.exec(text);
        number = n ? Number(n[1]) : undefined;
      } else if (/^(part|pt)\s*\d+$/i.test(text)) {
        // A chapter posted in parts: "Chapter 0112 Hassan Sabbah (Part 1) (Part 2)".
        // The title is the text before the links on that line.
        let title = '';
        for (let node = a.prev; node && !(node.type === 'tag' && node.name === 'br'); node = node.prev) {
          if (node.type === 'text') title = node.data + title;
          else if (node.type === 'tag' && node.name !== 'a') title = $(node).text() + title;
        }
        title = title.replace(/[()]/g, ' ').replace(/\s+/g, ' ').trim();
        const part = /(\d+)/.exec(text);
        name = (title || 'Chapter') + ', ' + text.replace(/^pt\s*/i, 'Part ');
        const n = /^chapter\s+(\d+)/i.exec(title);
        number = n && part ? Number(n[1]) + Number(part[1]) / 10 : undefined;
      }
      chapters.push({ name, path: chapterPath, chapterNumber: number });
    });

    return {
      path,
      name: NOVEL.name,
      cover: $('meta[property="og:image"]').attr('content') || NOVEL.cover,
      author: field($, content, 'Author'),
      artist: field($, content, 'Illustrator'),
      summary: summary.join('\n\n'),
      status: NovelStatus.Ongoing,
      chapters,
    };
  },

  async parseChapter(path) {
    const $ = await page(path);
    const content = $('.post-content').first();
    // Share buttons, the "Previous | Main | Next" line and support plugs.
    content.find('.sharedaddy, script, style, ins, iframe').remove();
    content.find('p').each((_, p) => {
      const t = $(p).text().replace(/[​ ]/g, ' ').trim();
      if (/^previous\s*\|\s*main\s*\|\s*next$/i.test(t) || /patreon|ko-fi|buy me a cookie/i.test(t)) $(p).remove();
    });
    return content.html() || '';
  },
};
