# Hosting book folders on a server

> **Status:** adding a server folder works (Browse > Repositories > Add book folder > WebDAV server). The quiet behaviour away from home described at the end is planned (see [book folders](../architecture/book-folders.md#book-folders-on-the-device-or-a-server)).

A book folder on a server is a WebDAV address the app can read: the same layout as on the device, one subfolder per novel and one EPUB per volume.

```
books/
  Mushoku Tensei/
    Vol 1.epub
    Vol 2.epub
  The Beginning After the End/
    ...
```

The app only reads (it lists folders and reads parts of files), so give it a **read-only** account. The address must be `https`: the app doesn't accept plain `http`.

## Option 1: nginx on a machine that already mounts the books

Good when a server already runs nginx with a certificate and has the NAS share mounted (the user's setup). nginx serves files and byte ranges by itself; listing a folder over WebDAV (`PROPFIND`) needs the `dav-ext` module.

On Debian or Ubuntu:

```sh
sudo apt install libnginx-mod-http-dav-ext apache2-utils
sudo htpasswd -c /etc/nginx/books.htpasswd reader
```

In the `server` block that already has TLS:

```nginx
location /books/ {
    alias /mnt/nas/books/;                                  # the mounted share
    dav_ext_methods PROPFIND OPTIONS;                       # folder listings
    limit_except GET HEAD PROPFIND OPTIONS { deny all; }    # read-only
    auth_basic "Books";
    auth_basic_user_file /etc/nginx/books.htpasswd;
    autoindex on;                                           # optional: browse it in a browser
}
```

Then `sudo nginx -t && sudo systemctl reload nginx`. In the app: address `https://<server>/books/`, user `reader`.

Check it from a computer:

```sh
curl -u reader -X PROPFIND -H "Depth: 1" https://<server>/books/
curl -u reader -r 0-99 -o /dev/null -w "%{http_code}\n" "https://<server>/books/<novel>/<file>.epub"   # 206 means ranges work
```

If the NAS mount drops, nginx serves the empty mount point instead of an error. The app treats an empty top level as "can't be reached", so nothing is marked missing, but keeping the mount healthy (for example `x-systemd.automount` in `/etc/fstab`) avoids it.

## Option 2: Synology's WebDAV Server

Nothing to run elsewhere; DSM does it.

1. **Package Center > WebDAV Server**: install it, open it, enable **HTTPS** (port 5006) and leave HTTP off: the app only uses https.
2. **Control Panel > User**: create a user (for example `reader`) with **read-only** permission on the shared folder that holds the books, and no other access.
3. In the app: address `https://<nas>:5006/<shared folder>/<books folder>/`, that user and password.

DSM's own certificate isn't trusted by phones; use a Let's Encrypt certificate (Control Panel > Security > Certificate) for a real domain, or reach it through Tailscale (below).

## Reading away from home

The app doesn't switch addresses (one address per book folder, by choice). If the server is only on your home network, either:

- **Tailscale** on the server (or the NAS, which has a package) and on the phone. The same address works everywhere and nothing is exposed to the internet. Recommended.
- **A reverse proxy on a public server** forwarding to the WebDAV server, with a real certificate. Works without a VPN app, but the login is then on the internet: use a long password for the read-only account.

Away from home without either, the app stays quiet: library updates skip the folder, and downloaded chapters read as normal (see [when the server can't be reached](../architecture/book-folders.md#when-the-server-cant-be-reached)). Turning on automatic download for the novels you're reading keeps the next chapters on the phone.
