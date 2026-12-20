from app.models.database import db, mysql_table_options, timestamp_type


class ApkRelease(db.Model):
    __tablename__ = 'apk_releases'
    __table_args__ = mysql_table_options.copy()

    id = db.Column(db.String(32), primary_key=True)
    version_code = db.Column(db.Integer, unique=True)
    version_name = db.Column(db.String(100))
    byte_size = db.Column(db.BigInteger, nullable=False)
    sha256 = db.Column(db.String(64))
    notes = db.Column(db.Text, nullable=False)
    status = db.Column(db.String(20), nullable=False)
    created_at = db.Column(timestamp_type, nullable=False)
    upload_expires_at = db.Column(timestamp_type, nullable=False)
    published_at = db.Column(timestamp_type)


class ApkChannel(db.Model):
    __tablename__ = 'apk_channels'
    __table_args__ = mysql_table_options.copy()

    name = db.Column(db.String(32), primary_key=True)
    version_code = db.Column(db.Integer, nullable=False)
