169
67
Import-Csv es ConvertFrom-Json
a Format-Table megsemmisiti az eredeti objektumokat ezert fontos a sorrend
mert a 9-est mashogyan az elso szovegkent masodik szamkent

A legmeglepobb az volt hogy itt tenyleg nem kell szoveget darabolni es oszlopokat szamolgatni mint Bashben az `awk`-kal vagy a `cut`-tal, hanem nev szerint lehet hivatkozni a mezokre (pl. `$_.Keresek`) Emellett az is jo hogy a script vegen nem kell megformazni a kimenetet mert az objektumokat utana egybol tovabb lehet adni a `Sort-Object`-nek vagy az `Export-Csv`-nek