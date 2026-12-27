import os, asyncio
os.environ["PORT"] = "20127"
import server
asyncio.run(server.main())
