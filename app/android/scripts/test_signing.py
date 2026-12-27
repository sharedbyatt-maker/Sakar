import base64
import unittest

from configure_signing import decode_keystore, property_value


class SigningTests(unittest.TestCase):
    def test_wrapped_inputs(self):
        for data in (b"abc", b"hello", bytes(range(256))):
            s = base64.b64encode(data).decode()
            for value in (s, s.rstrip("="), '"' + s + '"', s[:4] + "\r\n" + s[4:],
                          "-----BEGIN CERTIFICATE-----\r\n" + s + "\r\n-----END CERTIFICATE-----",
                          base64.urlsafe_b64encode(data).decode(), s[:4] + "\\n" + s[4:]):
                self.assertEqual(decode_keystore(value), data)

    def test_reject_invalid_input(self):
        for s in ("", "bad$", "ab=c", "===", "___", "q", "abcde=", "PKCS12 text"):
            with self.assertRaises(ValueError):
                decode_keystore(s)

    def test_java_properties(self):
        self.assertEqual(property_value(" :\\ဧ"), r"\u0020\u003a\u005c\u1027")
