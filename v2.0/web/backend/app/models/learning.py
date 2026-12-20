"""Extensión escolar compatible con las cuentas y perfiles existentes."""

from app.models.database import db, mysql_table_options, timestamp_type


class AdultLearningProfile(db.Model):
    __tablename__ = 'adult_learning_profiles'
    __table_args__ = mysql_table_options.copy()

    account_id = db.Column(db.String(50), db.ForeignKey('mobile_accounts.id', ondelete='CASCADE'), primary_key=True)
    is_teacher = db.Column(db.Boolean, nullable=False, default=False)


class Classroom(db.Model):
    __tablename__ = 'classrooms'
    __table_args__ = (
        db.UniqueConstraint('owner_id', 'name', name='uq_classroom_owner_name'),
        mysql_table_options.copy(),
    )

    id = db.Column(db.String(32), primary_key=True)
    owner_id = db.Column(db.String(50), db.ForeignKey('mobile_accounts.id', ondelete='CASCADE'), nullable=False)
    name = db.Column(db.String(100), nullable=False)


class ClassroomStudent(db.Model):
    __tablename__ = 'classroom_students'
    __table_args__ = mysql_table_options.copy()

    child_id = db.Column(db.String(50), db.ForeignKey('children.id', ondelete='CASCADE'), primary_key=True)
    classroom_id = db.Column(db.String(32), db.ForeignKey('classrooms.id', ondelete='CASCADE'), nullable=False)


class LearningAssignment(db.Model):
    __tablename__ = 'learning_assignments'
    __table_args__ = (
        db.UniqueConstraint('owner_id', 'client_id', name='uq_learning_assignment_client'),
        db.Index('ix_learning_assignment_child', 'owner_id', 'child_id', 'created_at', 'id'),
        mysql_table_options.copy(),
    )

    id = db.Column(db.String(32), primary_key=True)
    owner_id = db.Column(db.String(50), db.ForeignKey('mobile_accounts.id', ondelete='CASCADE'), nullable=False)
    child_id = db.Column(db.String(50), db.ForeignKey('children.id', ondelete='CASCADE'), nullable=False)
    client_id = db.Column(db.String(64), nullable=False)
    activity = db.Column(db.String(48), nullable=False)
    expected_rounds = db.Column(db.SmallInteger, nullable=False)
    completed_rounds = db.Column(db.SmallInteger, nullable=False, default=0)
    elapsed_seconds = db.Column(db.Integer, nullable=False, default=0)
    created_at = db.Column(timestamp_type, nullable=False)
    started_at = db.Column(timestamp_type)
    updated_at = db.Column(timestamp_type)
    submitted_at = db.Column(timestamp_type)
    completed_at = db.Column(timestamp_type)
    demographics = db.Column(db.JSON, nullable=False)
    result_id = db.Column(db.Integer, db.ForeignKey('test_results.id', ondelete='SET NULL'), unique=True)


class LearningRound(db.Model):
    __tablename__ = 'learning_rounds'
    __table_args__ = mysql_table_options.copy()

    assignment_id = db.Column(db.String(32), db.ForeignKey('learning_assignments.id', ondelete='CASCADE'), primary_key=True)
    ordinal = db.Column(db.SmallInteger, primary_key=True)
    metrics = db.Column(db.JSON, nullable=False)


class StudentAccessCode(db.Model):
    __tablename__ = 'student_access_codes'
    __table_args__ = mysql_table_options.copy()

    digest = db.Column(db.String(64), primary_key=True)
    assignment_id = db.Column(db.String(32), db.ForeignKey('learning_assignments.id', ondelete='CASCADE'), nullable=False, index=True)
    expires_at = db.Column(timestamp_type, nullable=False, index=True)
    closed_at = db.Column(timestamp_type)


class StudentSession(db.Model):
    __tablename__ = 'student_sessions'
    __table_args__ = mysql_table_options.copy()

    assignment_id = db.Column(db.String(32), db.ForeignKey('learning_assignments.id', ondelete='CASCADE'), primary_key=True)
    token_hash = db.Column(db.String(64), nullable=False, unique=True)
    expires_at = db.Column(timestamp_type, nullable=False)
    speech_requests = db.Column(db.SmallInteger, nullable=False, default=0)


class StudentCodeRate(db.Model):
    __tablename__ = 'student_code_rates'
    __table_args__ = mysql_table_options.copy()

    scope = db.Column(db.String(80), primary_key=True)
    window = db.Column(db.BigInteger, primary_key=True, index=True)
    attempts = db.Column(db.Integer, nullable=False, default=0)
