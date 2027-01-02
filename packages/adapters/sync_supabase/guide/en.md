# Set up the server to sync away from home

[Español](es.md)

With a server, the household's phones catch up even when they're not on the same WiFi. Whoever created the household sets it up once, ideally on a computer. Supabase's free plan is enough.

## 1. Create the server

1. Go to [supabase.com](https://supabase.com) and create an account if you don't have one.
2. Create a new project. Choose the region closest to your home. Any name will do.
3. Supabase asks for a database password. Keep it, but don't enter it in the app: the app doesn't need it.

Supabase takes a few minutes to get it ready.

## 2. Paste the file

1. Open [this file](../server/home_tasks_mailbox.sql) and copy all of it. The copy button is at the top right.
2. In your Supabase project, open **SQL Editor**.
3. Paste the file and press **Run**.

If Supabase warns that some `home_tasks_mailbox_*` functions are public, that's on purpose: each one checks that the caller belongs to your household. You can repeat this step without losing anything.

## 3. Copy the two details

In your project, press **Connect** and copy:

- **Project URL**. It looks like `https://abcd.supabase.co`.
- **Publishable key**, the public key. It starts with `sb_publishable_`.

Don't use the secret key, the one that starts with `sb_secret_`: it gives access to the whole project. The app doesn't accept it.

Send both details to your phone, for example in a message to yourself.

## 4. Enter them in the app

On the phone that created the household, open **Settings → Sync → Sync away from home**, paste both details and tap **Check and save**.

The other phones get it when they sync at home or scan the household code.

## If something doesn't work

| The app says | What to do |
| :--- | :--- |
| The server isn't ready yet | Repeat step 2. Make sure you pasted the whole file. |
| The server doesn't accept this key | Copy the **Publishable key** again. |
| Couldn't check | Make sure you're online and the URL is your project's. |
| Supabase paused the server | The free plan pauses projects with little use. Go to supabase.com and turn it back on. |
| The server is out of space | Free up space at supabase.com or use another project. |

## Your data

The phones encrypt the data before sending it, and Supabase can't read it. It does see when there are changes, how many and from which device. The household code lets anyone see and change the data: only give it to your people.
