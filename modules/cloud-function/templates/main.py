import functions_framework
import json
import logging

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

@functions_framework.cloud_event
def main(cloud_event):
    """
    Cloud Function entry point for processing events.
    
    Args:
        cloud_event: CloudEvent object containing event data
    """
    try:
        # Log the event
        logger.info(f"Processing event: {cloud_event.get_type()}")
        logger.info(f"Event data: {cloud_event.data}")
        
        # Process the event data
        event_data = cloud_event.data
        
        # Add your business logic here
        result = process_event(event_data)
        
        logger.info(f"Event processed successfully: {result}")
        return {"status": "success", "result": result}
        
    except Exception as e:
        logger.error(f"Error processing event: {str(e)}")
        # Re-raise the exception to trigger retries
        raise e

def process_event(event_data):
    """
    Process the event data and perform business logic.
    
    Args:
        event_data: The event data to process
        
    Returns:
        dict: Result of processing
    """
    # Implement your event processing logic here
    
    return {
        "processed_at": "2024-01-01T00:00:00Z",
        "event_type": event_data.get("eventType", "unknown"),
        "message": "Event processed successfully"
    }
