# AVENOR — Digital Studio

AVENOR is an independent digital design and technology studio concept.

## Website
After GitHub Pages is enabled:
https://alisanjooui9-lang.github.io/AVENOR/

## Pages
- `index.html` — bilingual landing page
- `services.html` — service catalogue
- `portfolio.html` — capability areas (not fabricated client case studies)
- `about.html` — studio principles
- `order.html` — client project brief builder
- `assets/css/site.css` — shared styles for inner pages
- `assets/js/order.js` — local project brief interaction

## Project request form
The form currently runs in the visitor's browser. It does not send, store, or transmit personal information. It generates a text brief that the visitor can copy and share through a separately agreed contact channel. A real submission system requires a secure backend and a verified contact destination.

## Deployment
In GitHub, open **Settings → Pages**, choose **Deploy from a branch**, select **main** and **/(root)**, then save.

## Technology
Static HTML, CSS and JavaScript. Technology choices for future projects should be based on security, maintainability, accessibility, performance and actual requirements.

## Transparency
Capability categories are not presented as completed customer projects. No customer testimonials, performance metrics, pricing claims or client partnerships are invented.

## Template library and site builder (prototype)
- `templates.html` — visual template catalogue (store, boutique, studio)
- `builder.html` — local builder dashboard with site settings, categories, product creation/edit/delete, price, discount, stock and image upload
- `store.html` — storefront preview
- `assets/js/builder.js` and `assets/js/store.js` — browser-side prototype logic

### Important deployment limitation
The current builder stores data in browser localStorage. The generated store preview reads data from the same browser only. A copied URL is not yet a publicly hosted independent store for other visitors. A production multi-store platform requires authenticated users, a server-side database, object storage for product images, server-side public store lookup by slug, deployment/routing, access controls, backups, and security testing. Payments and order processing are not implemented.
