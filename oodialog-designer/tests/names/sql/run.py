import sqlite3,sys
c=sqlite3.connect(':memory:')
for s in open(sys.argv[1]).read().split(';'):
    for r in c.execute(s): print(r)
