# Live PC view

This developer preview serves the dashboard from the Android phone over HTTPS. It polls the phone every 2.5 seconds while the tab is open. The browser can see balances and transactions, but cannot change them. No JSON transfer is needed per update.

## One-time test setup

1. Connect the phone and Windows PC to the same Wi-Fi. On the phone, open **Your money → Live PC view** and note the Wi-Fi IPv4 address.
2. On Windows, install [mkcert](https://github.com/FiloSottile/mkcert). Run these commands in a private folder. Replace the example IP with the address on your phone.

   ```powershell
   mkcert -install
   mkcert -cert-file phone-cert.pem -key-file phone-key.pem 192.168.1.42
   Get-Content phone-cert.pem, phone-key.pem | Set-Content -Encoding ascii phone-identity.pem
   ```

3. Transfer only the generated phone identity to your own phone. Tap **Start sharing**, choose the file once, then remove the extra copy from Downloads. Keep the CA private key on the PC. Untrust the test CA when you no longer need it.
4. Open the private HTTPS link shown on the phone in your PC browser. Keep the Android app running. Dismiss the panel, record a sample transaction and wait a few seconds for the browser to update.
5. Return to **Live PC view → Stop sharing**. The PC should report a disconnect. Next time, start sharing and open the new session link. If the phone IP changes, make a certificate for the new address and select **Use a different TLS identity**.

If the browser reports a certificate error, check the IP and PC trust setup. If it cannot connect at all, check whether the Wi-Fi network permits connected devices to reach one another.

The server listens on the selected private address only. It uses standard TLS and a fresh random session token sent in an authorization header. Treat the link as private. The app stores the imported identity in app-private storage and excludes it from ledger backups. The Android activity/process must remain available. Automatic pairing and two-way edits are separate work.
