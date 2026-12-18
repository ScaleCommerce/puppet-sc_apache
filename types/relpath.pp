# A plain relative path such as 'media' or 'out/pictures'.
# No regex: sc_apache::static escapes it before it reaches Apache.
type Sc_apache::Relpath = Pattern[/\A[A-Za-z0-9_.-]+(\/[A-Za-z0-9_.-]+)*\z/]
