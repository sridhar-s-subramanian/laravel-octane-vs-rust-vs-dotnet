use laravel::model::{BelongsTo, model};
use laravel::time::Timestamp;

use super::Slot;

#[model]
pub struct Booking {
    pub id: i64,
    pub user_id: i64,
    pub slot_id: i64,
    pub guests: i32,
    pub status: String,
    pub created_at: Option<Timestamp>,
    pub updated_at: Option<Timestamp>,

    #[belongs_to]
    pub slot: BelongsTo<Slot>,
}
