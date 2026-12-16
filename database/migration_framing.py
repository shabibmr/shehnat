"""Conservative lexical framing check for reviewed repository migrations, not a SQL parser."""
import re

DOLLAR=re.compile(r"\$(?:[A-Za-z_][A-Za-z_0-9]*)?\$")
WORD=re.compile(r"[A-Za-z_][A-Za-z_0-9$]*")

def statement_heads(source):
    """Return leading words of semicolon-terminated top-level statements.
    Ignore quoted strings/identifiers, nested comments and dollar-quoted routine bodies.
    Reject unsupported client meta commands or unterminated constructs.
    """
    i=0
    n=len(source)
    head=[]
    active=False
    statements=[]
    while i<n:
        ch=source[i]
        if ch.isspace():
            i+=1;continue
        if source.startswith("--",i):
            end=source.find("\n",i)
            i=n if end<0 else end+1;continue
        if source.startswith("/*",i):
            depth=1;i+=2
            while depth and i<n:
                if source.startswith("/*",i):depth+=1;i+=2
                elif source.startswith("*/",i):depth-=1;i+=2
                else:i+=1
            if depth:raise ValueError("unterminated SQL comment")
            continue
        if ch=="\\":
            raise ValueError("unsupported SQL client command")
        if ch==";":
            if active:statements.append(tuple(head))
            head=[];active=False;i+=1;continue
        if ch in ("'",'"'):
            # SQL standard strings, E'' escape strings and doubled quote escapes.
            quote=ch
            escaped=quote=="'" and i>0 and source[i-1] in "Ee" and (i==1 or not (source[i-2].isalnum() or source[i-2] in "_$"))
            active=True;i+=1
            while i<n:
                if escaped and source[i]=="\\":i+=2;continue
                if source[i]==quote:
                    if i+1<n and source[i+1]==quote:i+=2;continue
                    i+=1;break
                i+=1
            else:raise ValueError("unterminated SQL quote")
            continue
        if ch=="$":
            match=DOLLAR.match(source,i)
            if match:
                tag=match.group();end=source.find(tag,match.end())
                if end<0:raise ValueError("unterminated dollar quote")
                active=True;i=end+len(tag);continue
        match=WORD.match(source,i)
        if match:
            active=True
            if len(head)<6:head.append(match.group().upper())
            i=match.end();continue
        active=True;i+=1
    if active:raise ValueError("unterminated SQL statement")
    return statements

def validate_transaction_frame(source,name):
    heads=statement_heads(source)
    if len(heads)<2 or heads[0]!=("BEGIN",) or heads[-1]!=("COMMIT",):
        raise ValueError("unsupported transaction frame: "+name)
    for head in heads[1:-1]:
        if not head:raise ValueError("unrecognized statement: "+name)
        if head[0] in {"BEGIN","COMMIT","END","ROLLBACK","ABORT","SAVEPOINT","RELEASE","VACUUM","COPY"} or head[:2] in {("START","TRANSACTION"),("PREPARE","TRANSACTION"),("SET","TRANSACTION"),("CREATE","DATABASE"),("DROP","DATABASE"),("ALTER","SYSTEM")}:
            raise ValueError("unsupported transaction or client operation: "+name)
    return True
