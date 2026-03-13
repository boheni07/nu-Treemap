from celery import Celery
import time
from database import SessionLocal, Tree

# Configure Celery (using redis as broker). Make sure Redis is running.
# Fallback to a local file/memory broker if Redis is not installed (for simplicity).
# For SQLite/Windows local testing without Redis, you can use SQLAlchemy as the broker.
celery_app = Celery("ai_tasks", broker="sqla+sqlite:///celerydb.sqlite")

@celery_app.task(name="process_tree_image")
def process_tree_image(tree_id: int):
    # Simulate processing time
    print(f"Starting AI dimension extraction for tree ID: {tree_id}")
    time.sleep(5) 
    
    # Update Database
    db = SessionLocal()
    try:
        tree = db.query(Tree).filter(Tree.id == tree_id).first()
        if tree:
            tree.status = "processing"
            db.commit()
            
            # Simulated AI model logic: 
            # Often AI-estimated height is slightly different from field measurement
            # Let's say it's user_height * 1.05 for demo.
            tree.ai_height = round(tree.height * 1.05, 2) if tree.height else 6.5
            tree.ai_dbh = round(tree.dbh * 0.98, 1) if tree.dbh else 18.0
            
            tree.status = "completed"
            db.commit()
            print(f"Database updated with AI results for tree {tree_id}.")
    except Exception as e:
        print(f"AI Worker Error: {e}")
        if 'tree' in locals() and tree:
            tree.status = "failed"
            db.commit()
    finally:
        db.close()
