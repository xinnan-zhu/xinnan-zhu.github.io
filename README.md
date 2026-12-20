# CS Academic Personal Homepage (Jekyll · GitHub Pages)

A clean, minimalist light-mode academic homepage built for Computer Science researchers, inspired by classic Jon Barron / AcademicPages layouts. Built on **GitHub Pages–native Jekyll** with structured YAML data files and BibTeX workflow support.

## Highlights

- **Clean Light Academic Design**: Pure white background, centered single-column layout (`960px`), crisp Lato typography, academic blue links, and subtle red award pills (`Oral` / `Spotlight`).
- **News Timeline**: Date-stamped updates (`YYYY.MM.DD`) with expandable archive.
- **Publications List**: Paper teaser thumbnails, `All / Selected` toggle, automatic self-author highlighting, expandable `Abstract` and `BibTeX` drawers with one-click copy.
- **BibTeX Sync**: Edit `_data/publications.yml` directly **or** maintain `publications.bib` and run `python3 scripts/bib2yaml.py`.
- **Complete Academic Sections**: About & Research Interests, News, Publications, Experience (Internships), Education, Honors & Awards, and Academic Service & Misc.

## Project Structure

```text
.
├── _config.yml                # Profile, bio, research interests, social links
├── _data/
│   ├── news.yml               # News timeline items
│   ├── publications.yml       # Paper list (title, authors, venue, abstract, bibtex, links)
│   ├── experience.yml         # Internships & visiting research
│   ├── education.yml          # Degrees, GPA, advisor
│   ├── awards.yml             # Honors & awards
│   └── service.yml            # Reviewing, teaching, open-source projects
├── _layouts/default.html      # Main HTML shell
├── _includes/                 # Modular Jekyll section templates
├── assets/
│   ├── css/style.css          # Minimal light academic styles
│   ├── js/main.js             # Selected filter, BibTeX/Abstract drawers, copy-to-clipboard
│   ├── img/                   # Avatar & white-background paper teaser figures
│   └── cv/                    # CV PDF placeholder
├── publications.bib           # Master BibTeX file (optional source of truth)
├── scripts/
│   ├── bib2yaml.py            # Sync publications.bib -> _data/publications.yml
│   └── local_preview.rb       # Zero-dependency local Jekyll preview server (macOS Ruby)
├── .github/workflows/jekyll.yml
└── preview.sh                 # One-command local preview launcher
```

## Local Preview

```bash
./preview.sh
```

Then open **http://127.0.0.1:4000** in your browser. Changes to `_config.yml`, `_data/*.yml`, CSS, or HTML appear on refresh.

## Updating Your Information

1. **Profile & Photo**: Edit `_config.yml` and place your photo at `assets/img/avatar.jpg` (update `author.avatar` in `_config.yml`).
2. **News**: Add entries at the top of `_data/news.yml`.
3. **Publications**: Edit `_data/publications.yml` directly, or edit `publications.bib` and run:
   ```bash
   python3 scripts/bib2yaml.py
   ```
4. **Experience / Education / Awards / Service**: Edit the corresponding YAML files in `_data/`.
5. **CV**: Replace `assets/cv/Xinnan_Zhu_CV.pdf` with your own CV PDF.

## Deploying to GitHub Pages (When Ready)

1. Create a GitHub repository named `<your-username>.github.io`.
2. Update `url: "https://<your-username>.github.io"` in `_config.yml`.
3. Push this directory to `main` and enable GitHub Pages in **Settings → Pages** (supports both native branch deploy and `.github/workflows/jekyll.yml`).
