import os, threading, unittest, urllib.request, urllib.error
from unittest.mock import patch
from http.server import ThreadingHTTPServer
from app import Handler

class HealthTests(unittest.TestCase):
    def setUp(self):
        self.server=ThreadingHTTPServer(("127.0.0.1",0),Handler)
        self.thread=threading.Thread(target=self.server.serve_forever)
        self.thread.start()
        self.url="http://127.0.0.1:"+str(self.server.server_port)
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.thread.join)
        self.addCleanup(self.server.shutdown)
    def test_live(self):
        with urllib.request.urlopen(self.url+"/healthz",timeout=2) as r:
            self.assertEqual(r.status,200)
    def test_not_ready(self):
        with patch.dict(os.environ,{"READY":"0"}):
            with self.assertRaises(urllib.error.HTTPError) as e:
                urllib.request.urlopen(self.url+"/readyz",timeout=2)
            self.assertEqual(e.exception.code,503)
