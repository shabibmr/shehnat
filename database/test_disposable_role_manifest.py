import unittest
from disposable_role_manifest import CAPABILITIES,ATTRIBUTES,render_role_preflight

class RoleManifestTests(unittest.TestCase):
    def fixture(self):
        return [dict(name=n,memberships=0,**dict.fromkeys(ATTRIBUTES,False)) for n in sorted(CAPABILITIES)]
    def test_only_known_capabilities(self):
        sql=render_role_preflight(self.fixture())
        self.assertEqual(sql.count("CREATE ROLE "),len(CAPABILITIES))
        self.assertNotIn("GRANT ",sql)
        self.assertNotIn("PASSWORD",sql)
    def test_refuse_privilege_membership_and_unknown(self):
        for k,v in [("login",True),("superuser",True),("memberships",1),("name","other")]:
            rows=self.fixture();rows[0][k]=v
            with self.assertRaises(ValueError):render_role_preflight(rows)
        with self.assertRaises(ValueError):render_role_preflight(self.fixture()[1:])
