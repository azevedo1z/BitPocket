# Refreshing the captured fixtures

`test/fixtures/captured/` holds responses of the real Bitbucket Cloud API,
scrubbed of everything personal. The tests in
`test/features/captured_responses_test.dart` parse them with the app's own
code and check that the hand-written fixtures use no key Bitbucket does not
send.

To capture them again (read-only requests, about 40):

1. Create a Bitbucket API token with the read scopes listed in the main
   README and set `BITPOCKET_SPIKE_EMAIL` and `BITPOCKET_SPIKE_TOKEN` in the
   environment. Never write the token to a file.
2. Copy the two scripts to a folder outside the repository and run them
   there, so the raw responses never sit in the working tree:

   ```sh
   python capture.py <path to this repository>
   python scrub.py <path to this repository>/test/fixtures/captured
   ```

3. Delete the folder with the raw responses and revoke the token.

`capture.py` reads the `fields` selectors from `lib/`, so it asks exactly
what the app asks. `scrub.py` keeps structure, enums, numbers and dates,
replaces every other string, and refuses to write a file in which a
captured private string survives.
