# notify-client

Typed client for the notification service.

```ts
import { sendMessage } from "notify-client";
const id = await sendMessage({ to: "user@example.com", body: "Hello" });
```

Set `NOTIFY_URL` to point at a non-production service; all settings are listed in the
[configuration reference](docs/config.md).
