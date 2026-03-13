from fastapi import FastAPI, File, UploadFile, Form
from fastapi.middleware.cors import CORSMiddleware
import uvicorn
import os

app = FastAPI(title="Tree Mapping System API")

# Configure CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], # For development
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

@app.get("/")
def read_root():
    return {"message": "Welcome to the Tree Mapping System API"}

import uuid
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from fastapi import Depends
from sqlalchemy.orm import Session
from database import get_db, Tree

os.makedirs("uploads", exist_ok=True)
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")

@app.get("/api/v1/trees/")
def get_trees(db: Session = Depends(get_db)):
    trees = db.query(Tree).all()
    
    # Format to match existing frontend expectation
    formatted_trees = []
    for t in trees:
        formatted_trees.append({
            "id": t.id,
            "photo_path": t.photo_path,
            "location": {"lat": t.latitude, "lng": t.longitude},
            "dimensions": {
                "height": t.height,
                "crown_width": t.crown_width,
                "clear_length": t.clear_length,
                "dbh": t.dbh
            },
            "ai_dimensions": {
                "height": t.ai_height,
                "dbh": t.ai_dbh
            },
            "status": t.status,
            "notes": t.notes,
            "created_at": t.created_at
        })
        
    return {"status": "success", "trees": formatted_trees}

@app.post("/api/v1/trees/")
async def create_tree(
    height: float = Form(...),
    crown_width: float = Form(...),
    clear_length: float = Form(...),
    dbh: float = Form(...),
    notes: str = Form(""),
    latitude: float = Form(None),
    longitude: float = Form(None),
    photo: UploadFile = File(...),
    db: Session = Depends(get_db)
):
    try:
        # Generate unique filename
        ext = os.path.splitext(photo.filename)[1]
        if not ext:
            ext = ".jpg"
        filename = f"{uuid.uuid4()}{ext}"
        filepath = os.path.join("uploads", filename)
        
        # Save file to disk
        with open(filepath, "wb") as f:
            f.write(await photo.read())
            
        # Save to DB
        new_tree = Tree(
            latitude=latitude,
            longitude=longitude,
            height=height,
            crown_width=crown_width,
            clear_length=clear_length,
            dbh=dbh,
            notes=notes,
            photo_path=filepath,
            status="pending"
        )
        db.add(new_tree)
        db.commit()
        db.refresh(new_tree)
        
        # Trigger Background AI Task
        try:
            from ai_worker import process_tree_image
            process_tree_image.delay(new_tree.id)
        except Exception as task_e:
            print(f"Failed to queue AI task: {task_e}")
        
        return {
            "status": "success", 
            "message": "Tree data received and saved",
            "data": {
                "id": new_tree.id,
                "photo_path": new_tree.photo_path,
                "location": {"lat": new_tree.latitude, "lng": new_tree.longitude},
                "dimensions": {
                    "height": new_tree.height,
                    "crown_width": new_tree.crown_width,
                    "clear_length": new_tree.clear_length,
                    "dbh": new_tree.dbh
                }
            }
        }
    except Exception as e:
        return JSONResponse(status_code=500, content={"status": "error", "message": str(e)})


if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8001)
