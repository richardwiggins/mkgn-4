# MK Geek Night

The Craft CMS 3 site behind https://mkgeeknight.co.uk.

Main plugins: Freeform and Redactor. The full list is in `craft/composer.json`.

## Requirements

- PHP 8.2 locally (Craft 3.9 doesn't support anything newer). Live runs PHP 7.4.
- MySQL 5.7 locally (MAMP). Live runs MariaDB 10.11.
- Composer
- Node and npm, for the front-end build only

## Folder layout

```
craft/            The Craft project, which is the server's home folder
  config/         Craft config, including project config (config/project/)
  templates/      Twig templates
  web/            Web root, which is the server's public_html
    assets/css/   SCSS sources and the compiled style.css
    assets/js/    Component scripts and the compiled scripts.js
  img/            Old design files, not deployed
deploy.sh         Sends committed code to live
pull-db.sh        Copies the live database and uploads to your local site
gulpfile.js       Front-end build
```

`Reverted-Nav` is the working branch, and the one that deploys. `master` only holds an abandoned sidebar navigation experiment.

## Local setup

These steps assume MAMP PRO.

1. **Create a host** for `mkgn4.local` with its document root set to `craft/web`, and PHP 8.2.
2. **Create `craft/.env`** from `craft/.env.example`. Use the live `SECURITY_KEY`, otherwise settings Craft encrypted in the database won't decrypt. MAMP's MySQL only accepts socket connections, so set:

   ```
   DB_DSN="mysql:unix_socket=/Applications/MAMP/tmp/mysql/mysql.sock;dbname=craft_mkgeeknight"
   ```

3. **Install the PHP packages** with MAMP's PHP:

   ```bash
   cd craft && /Applications/MAMP/bin/php/php8.2.35/bin/php /Applications/MAMP/bin/php/composer install
   ```

4. **Copy live content down:**

   ```bash
   ./pull-db.sh
   ```

The control panel is at `/admin`. Log in with your live account.

## Front-end build

```bash
npm install
```

```bash
npx gulp watch
```

Commit any change to the SCSS or JavaScript sources together with the compiled files it produces.

## Copying live content down

`pull-db.sh` backs up your local database, imports a fresh copy of the live one, syncs live uploads into `craft/web/uploads`, and runs `craft up`. Add `--no-uploads` to skip the uploads. The first sync is about 180 MB.

## Deploying

The server is reached with `ssh mkgn`, an alias in `~/.ssh/config` that uses the `~/.ssh/mkgn4_ed25519` key. Craft sits in the home folder and `public_html` is the web root.

1. Commit to `Reverted-Nav` and push it to GitHub:

   ```bash
   git push mkgn-4 Reverted-Nav
   ```

2. Preview what would change on live:

   ```bash
   ./deploy.sh --dry-run
   ```

3. Deploy:

   ```bash
   ./deploy.sh
   ```

   It refuses to run with uncommitted changes or when `Reverted-Nav` doesn't match GitHub. It asks you to type `yes`, backs up the live database, copies the committed files, then runs `composer install` and `craft up` on the server.

- Only committed files are sent, so `.env`, uploads and local experiments never reach live.
- Nothing is deleted on the server. To remove a file from live, delete it there by hand after deploying.
- **Add short-link redirects in `craft/web/.htaccess` here, not on the server.** A deploy overwrites the server's copy.
- **Make changes to sections and fields locally, not on the live control panel.** Live allows admin changes, and in 2024 the Quick Links section, Cover Photo and Links fields, the cover transform and the button block were each created separately on live and locally. Git now holds live's versions. Change them in the local control panel, commit `craft/config/project/`, and `craft up` applies it on live.
- **Don't update Craft or plugins on live.** Update locally, commit `composer.json`, `composer.lock` and the project config, then deploy.

## What isn't in git

| What | Where it lives |
|---|---|
| `craft/.env` | On the server, and your own local copy |
| `craft/config/license.key` | On the server, and your local copy |
| Uploads (`public_html/uploads`) | On the server; `pull-db.sh` copies them down |
| Image caches and `cpresources` | Generated automatically |
| `vendor/` and `node_modules/` | Installed by Composer and npm |
| Database dumps | Never commit them |

## Known issues

- Imager was removed from live in April 2025, but `templates/_includes/blocks/contentSplit.html` and `featureImage.html` still call it. They'd fail if those blocks were used.
- Live runs PHP 7.4 on the command line, and `public_html/.htaccess` has a cPanel handler for PHP 7.0. Both are past end of life, and so is Craft 3. An upgrade to Craft 4 or 5 is worth planning.
- `public_html/assets/img/MKC_maps_BL.jpg` and `~/uploads/photos` exist only on live. Deploys leave them alone.
