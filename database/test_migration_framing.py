import unittest
from migration_framing import validate_transaction_frame

class FramingTests(unittest.TestCase):
    def test_function_bodies_comments_and_literals(self):
        source="""BEGIN;
-- COMMIT;
CREATE FUNCTION f() RETURNS void LANGUAGE plpgsql AS $body$
BEGIN
 PERFORM 'COMMIT;';
END;
$body$;
/* outer /* ROLLBACK; */ comment */
SELECT 'COMMIT;''x';
COMMIT;"""
        self.assertTrue(validate_transaction_frame(source,"fixture"))
    def test_reject_early_commit_and_client_commands(self):
        for middle in ["COMMIT; BEGIN;", "ROLLBACK;", "PREPARE TRANSACTION 'x';", "COPY a FROM STDIN;", "\\i other.sql", "SELECT $bad$not closed;", "SELECT 'unterminated;"]:
            with self.subTest(middle=middle),self.assertRaises(ValueError):
                validate_transaction_frame("BEGIN;\n"+middle+"\nCOMMIT;","fixture")
