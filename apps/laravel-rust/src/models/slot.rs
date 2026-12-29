use laravel::model::model;
use laravel::time::Timestamp;

#[model]
pub struct Slot {
    pub id: i64,
    pub venue_id: i64,
    pub starts_at: Timestamp,
    pub capacity: i32,
    pub booked: i32,
    pub created_at: Option<Timestamp>,
    pub updated_at: Option<Timestamp>,
}
