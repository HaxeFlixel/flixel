package flixel.physics;

import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.tile.FlxBaseTilemap;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxDirectionFlags;
import flixel.util.FlxSignal;

using flixel.physics.FlxCollider.FlxColliderUtil;

typedef ProcessCallback = (IFlxCollider, IFlxCollider)->Bool;
typedef Processer = (a:IFlxCollider, b:IFlxCollider, callback:ProcessCallback)->Bool;
typedef OverlapComputer = (a:IFlxCollider, b:IFlxCollider, result:FlxPoint)->FlxPoint;

/**
 * Various collision shapes that are handled by flixel, and a CUSTOM shape allowing you to handle shapes yourself
 * 
 * @since 6.3.0
 */
enum FlxColliderShape
{
	/** Axis-aligned bounding box, a rectangle that cannot rotate. The default shape */
	AABB;
	
	// CIRCLE; // coming soon
	
	/**
	 * A custom shape that can compute it's own overlap.
	 * 
	 * @param   name            This shape's identifier, useful for resolving two custom shapes
	 * @param   computeOverlap  A function that takes two colliders and determines how much
	 *                          they overlap, and in which direction
	 */
	CUSTOM(name:String, computeOverlap:(collider:IFlxCollider, ?result:FlxPoint)->FlxPoint);
}

/**
 * Various collision types used when handling collision between colliders and groups of colliders
 * 
 * @since 6.3.0
 */
enum FlxColliderType
{
	/** Colliders that contain a single shape */
	SHAPE(shape:FlxColliderShape);
	
	/** Special type that processes colliding objects against nearby tiles */
	TILEMAP;
	
	/**
	 * A type consisting of multiple "child" colliders, where, unlike groups, the colliders are not
	 * individually added to the quad tree, but checked against the parent's bounds before using
	 * the given `processer` to check each child
	 * 
	 * @param   processer  A function called on any child colliders whos bounds overlap the given collider
	 */
	MULTI(processer:(collider:IFlxCollider, func:(IFlxCollider)->Bool)->Bool);
}

/**
 * The core collision object in flixel
 * 
 * @since 6.3.0
 */
class FlxCollider
{
	/**  The axis-aligned world bounds of this collider */
	public var bounds(default, null):FlxRect = FlxRect.get();
	
	/**  The world position of this collider prior to this frame's update */
	public var last(default, null):FlxPoint = FlxPoint.get();
	
	public var velocity(default, null):FlxPoint = FlxPoint.get();
	
	public var acceleration(default, null):FlxPoint = FlxPoint.get();
	
	public var dragMode:FlxDragMode = INERTIAL;
	
	public var drag:FlxForceType = NONE;
	
	public var maxVelocity:FlxForceType = NONE;
	
	public var allowCollisions = FlxDirectionFlags.ANY;
	
	public var touching = FlxDirectionFlags.NONE;
	
	public var wasTouching = FlxDirectionFlags.NONE;
	
	/** Whether the collider can be moved by other colliders */
	public var immovable = false;
	
	public var mass = 1.0;
	
	/** The amount of momentum conserved after a collision, defaults to `0` meaning, collisions will stop the collider */
	public var elasticity = 0.0;
	
	public var onPreSeparate = new FlxTypedSignal<(collider:IFlxCollider)->Void>();
	public var onSeparate = new FlxTypedSignal<(collider:IFlxCollider, overlapX:Float, overlapY:Float)->Void>();
	public var onCollide = new FlxTypedSignal<(collider:IFlxCollider, overlapX:Float, overlapY:Float)->Void>();
	
	/**
	 * Whether this sprite is dragged along with the horizontal movement of objects it collides with
	 * (makes sense for horizontally-moving platforms in platformers for example). Use values
	 * IMMOVABLE, ALWAYS, HEAVIER or NEVER
	 */
	public var collisionXDrag:FlxCollisionDragType = IMMOVABLE;

	/**
	 * Whether this sprite is dragged along with the vertical movement of objects it collides with
	 * (for sticking to vertically-moving platforms in platformers for example). Use values
	 * IMMOVABLE, ALWAYS, HEAVIER or NEVER
	 */
	public var collisionYDrag:FlxCollisionDragType = NEVER;
	
	public var x(get, set):Float;
	
	public var y(get, set):Float;
	
	public var width(get, set):Float;
	
	public var height(get, set):Float;
	
	public var halfWidth(get, never):Float;
	
	public var halfHeight(get, never):Float;
	
	public var centerX(get, never):Float;
	
	public var centerY(get, never):Float;
	
	public var left(get, never):Float;
	
	public var right(get, never):Float;
	
	public var top(get, never):Float;
	
	public var bottom(get, never):Float;
	
	/** The distance this collider has moved this frame */
	public var deltaX(get, never):Float;
	
	/** The distance this collider has moved this frame */
	public var deltaY(get, never):Float;
	
	/** Whether this collider will update its position, velocity and acceleration */
	public var moves:Bool;
	
	public var type:FlxColliderType = SHAPE(AABB);
	
	/**
	 * Creates a new collider
	 * 
	 * @param   type  Defaults to `SHAPE(AABB)`
	 */
	public function new ()
	{
	}
	
	public function destroy()
	{
		bounds = FlxDestroyUtil.destroy(bounds);
		last = FlxDestroyUtil.destroy(last);
		velocity = FlxDestroyUtil.destroy(velocity);
		acceleration = FlxDestroyUtil.destroy(acceleration);
		onPreSeparate.removeAll();
		onSeparate.removeAll();
		onCollide.removeAll();
	}
	
	public function update(elapsed:Float)
	{
		last.set(x, y);
		if (moves)
		{
			final lastVelocityX = velocity.x;
			final lastVelocityY = velocity.y;
			velocity.x += acceleration.x * elapsed;
			velocity.y += acceleration.y * elapsed;
			
			applyDrag(elapsed);
			constrainVelocity();
			
			x += (lastVelocityX + 0.5 * (velocity.x - lastVelocityX)) * elapsed;
			y += (lastVelocityY + 0.5 * (velocity.y - lastVelocityY)) * elapsed;
		}
	}
	
	function applyDrag(elapsed:Float)
	{
		switch drag
		{
			case NONE:
			case ORTHO(dragX, dragY):
				
				if (dragX > 0)
					velocity.x = FlxColliderUtil.applyDrag1D(velocity.x, acceleration.x, dragX * elapsed, dragMode);
				
				if (dragY > 0)
					velocity.y = FlxColliderUtil.applyDrag1D(velocity.y, acceleration.y, dragY * elapsed, dragMode);
				
			case LINEAR(drag):
				
				final apply = switch dragMode
				{
					case ALWAYS: true;
					case INERTIAL: acceleration.isZero();
					case SKID: velocity.dot(acceleration) < 0;
				}
				
				if (apply)
				{
					final speed = velocity.length;
					final frameDrag = FlxColliderUtil.getDrag1D(speed, drag) * elapsed;
					velocity.length = speed + drag;
				}
		}
	}
	
	function constrainVelocity()
	{
		switch maxVelocity
		{
			case NONE:
			case ORTHO(maxX, maxY):
				if (maxX > 0)
				{
					if (velocity.x > maxX)
						velocity.x = maxX;
					else if (velocity.x < -maxX)
						velocity.x = -maxX;
				}
				
				if (maxY > 0)
				{
					if (velocity.y > maxY)
						velocity.y = maxY;
					else if (velocity.y < -maxY)
						velocity.y = -maxY;
				}
			case LINEAR(max):
				
				final speed = velocity.length;
				if (speed > max)
					velocity.scale(max / speed, max / speed);
		}
	}
	
	/**
	 * The smallest rect that contains the object in it's current and last position
	 * 
	 * @param   rect  Optional point to store the result, if `null` one is created
	 * @since 6.2.0
	 */
	public function getDeltaRect(?rect:FlxRect)
	{
		if (rect == null)
			rect = FlxRect.get();
		
		rect.x = bounds.x > last.x ? last.x : bounds.x;
		rect.right = (bounds.x > last.x ? bounds.x : last.x) + bounds.width;
		rect.y = bounds.y > last.y ? last.y : bounds.y;
		rect.bottom = (bounds.y > last.y ? bounds.y : last.y) + bounds.height;
		
		return rect;
	}
	
	/** The distance this collider has moved this frame */
	public inline function getDelta(?result:FlxPoint):FlxPoint
	{
		return result == null ? FlxPoint.get(deltaX, deltaY) : result.set(deltaX, deltaY);
	}
	
	/** The center of this collider, using the half width and height */
	public inline function getCenter(?result:FlxPoint):FlxPoint
	{
		return result == null ? FlxPoint.get(centerX, centerY) : result.set(centerX, centerY);
	}
	
	inline function get_x():Float { return bounds.x; }
	inline function get_y():Float { return bounds.y; }
	inline function get_width():Float { return bounds.width; }
	inline function get_height():Float { return bounds.height; }
	inline function get_halfWidth():Float { return bounds.width * 0.5; }
	inline function get_halfHeight():Float { return bounds.height * 0.5; }
	
	inline function set_x(value:Float):Float { return bounds.x = value; }
	inline function set_y(value:Float):Float { return bounds.y = value; }
	inline function set_width(value:Float):Float { return bounds.width = value; }
	inline function set_height(value:Float):Float { return bounds.height = value; }
	
	inline function get_centerX():Float { return bounds.x + halfWidth; }
	inline function get_centerY():Float { return bounds.y + halfHeight; }
	inline function get_left():Float { return bounds.left; }
	inline function get_right():Float { return bounds.right; }
	inline function get_top():Float { return bounds.top; }
	inline function get_bottom():Float { return bounds.bottom; }
	
	inline function get_deltaX():Float { return x - last.x; }
	inline function get_deltaY():Float { return y - last.y; }
}

/**
 * Various collision helpers
 * 
 * @since 6.3.0
 */
class FlxColliderUtil
{
	/**
	 * A tween-like function that takes a starting velocity and some other factors and returns an altered velocity.
	 *
	 * @param   velocity      The x or y component of the starting speed
	 * @param   acceleration  The rate at which the velocity is changing.
	 * @param   drag          The deceleration of the object
	 * @param   max           An absolute value cap for the velocity (0 for no cap).
	 * @param   elapsed       The amount of time passed in to the latest update cycle
	 * @return  The altered velocity value.
	 */
	public static function applyDrag1D(velocity:Float, acceleration:Float, drag:Float, mode:FlxDragMode):Float
	{
		final apply = velocity != 0 && switch mode
		{
			case ALWAYS: true;
			case INERTIAL: acceleration == 0;
			case SKID: (acceleration == 0 || ((acceleration > 0) != (velocity > 0)));
		}
		
		return apply ? getDrag1D(velocity, drag) : velocity;
	}
	
	public static function getDrag1D(velocity:Float, drag:Float):Float
	{
		return if (velocity > 0 && velocity - drag > 0)
			velocity - drag;
		else if (velocity < 0 && velocity + drag < 0)
			velocity + drag;
		else
			0;
	}
	
	/**
	 * Checks whether the two objects' delta rects overlap
	 * @see FlxCollision.getDeltaRect
	 * @since 6.3.0
	 */
	overload public static inline extern function overlapsDelta(a:IFlxCollider, b:IFlxCollider)
	{
		return overlapsDeltaHelper(a.getCollider(), b.getCollider());
	}
	
	/**
	 * Checks whether the two colliders' delta rects overlap
	 * 
	 * @see FlxCollider.getDeltaRect
	 * @since 6.3.0
	 */
	overload public static inline extern function overlapsDelta(a:FlxCollider, b:FlxCollider)
	{
		return overlapsDeltaHelper(a, b);
	}
	
	static function overlapsDeltaHelper(a:FlxCollider, b:FlxCollider)
	{
		final rect1 = a.getDeltaRect();
		final rect2 = b.getDeltaRect();
		
		final result = rect1.overlaps(rect2);
		
		rect1.put();
		rect2.put();
		return result;
	}
	
	/**
	 * Checks whether the two objects' bounds overlap
	 * 
	 * @since 6.3.0
	 */
	overload public static inline extern function overlapsBounds(a:IFlxCollider, b:IFlxCollider)
	{
		return overlapsBoundsHelper(a.getCollider(), b.getCollider());
	}
	
	/**
	 * Checks whether the two colliders' bounds overlap
	 * 
	 * @since 6.3.0
	 */
	overload public static inline extern function overlapsBounds(a:FlxCollider, b:FlxCollider)
	{
		return overlapsBoundsHelper(a, b);
	}
	
	static function overlapsBoundsHelper(a:FlxCollider, b:FlxCollider)
	{
		return a.bounds.overlaps(b.bounds);
	}
	
	public static function process(a:IFlxCollider, b:IFlxCollider, func:(IFlxCollider, IFlxCollider)->Bool):Bool
	{
		final colliderA = a.getCollider();
		final colliderB = b.getCollider();
		// Note: was &&, caused double func calls on two shapes, is there a case where we still wanna process subs there?
		// return func(a, b) || processHelper(a, b, colliderA, colliderB, func);
		return processHelper(a, b, colliderA, colliderB, func);
	}
	
	static function processHelper(a:IFlxCollider, b:IFlxCollider, colliderA:FlxCollider, colliderB:FlxCollider, func:(IFlxCollider, IFlxCollider)->Bool):Bool
	{
		return switch colliderA.type
		{
			case TILEMAP:
				final tilemap:FlxBaseTilemap<FlxObject> = cast a;
				return tilemap.forEachTileOverlappingCollider(b, (tile)->processHelper(tile, b, tile.getCollider(), colliderB, func), false);
			case MULTI(processer):
				return processer(b, (childA)->processHelper(childA, b, childA.getCollider(), colliderB, func));
			case SHAPE(shape):
				return switch colliderB.type
				{
					case TILEMAP:
						final tilemap:FlxBaseTilemap<FlxObject> = cast b;
						return tilemap.forEachTileOverlappingCollider(a, (tile)->processHelper(a, tile, colliderA, tile.getCollider(), func), false);
					case MULTI(processer):
						return processer(a, (childB)->processHelper(a, childB, colliderA, childB.getCollider(), func));
					case SHAPE(shape):
						return func(a, b);
				}
		}
	}
	
	/**
	 * Calculates the minimum amount of motion needed to separate the two colliders.
	 * This will Take their latest movement into account when determing which direction(s) to separate
	 * 
	 * @param   result  Optional point to use for the result
	 */
	public static function computeOverlap(a:IFlxCollider, b:IFlxCollider, ?result:FlxPoint):FlxPoint
	{
		final colliderA = a.getCollider();
		final colliderB = b.getCollider();
		return switch [colliderA.type, colliderB.type]
		{
			case [SHAPE(shapeA), SHAPE(shapeB)]:
				computeShapeOverlapHelper(a, b, colliderA, colliderB, shapeA, shapeB, result);
			case [TILEMAP, TILEMAP]| [TILEMAP, _] | [_, TILEMAP]:
				computeBoundsOverlap(colliderA, colliderB, result);// TODO
			default:
				throw "Cannot compute overlap with a MULTI collider";
		}
	}
	
	/**
	 * Calculates the minimum amount of motion needed to separate the two colliders.
	 * This will Take their latest movement into account when determing which direction(s) to separate
	 * 
	 * @param   result  Optional point to use for the result
	 */
	public static function computeShapeOverlap(a:IFlxCollider, b:IFlxCollider, shapeA:FlxColliderShape, shapeB:FlxColliderShape, ?result:FlxPoint):FlxPoint
	{
		return switch [shapeA, shapeB]
		{
			case [CUSTOM(_, func), _]: func(b, result);
			case [_, CUSTOM(_, func)]: func(a, result).negate();
			case [AABB, AABB]: computeBoundsOverlap(a.getCollider(), b.getCollider(), result);
			case [shapeA, shapeB]: throw 'Unexpected types: [$shapeA, $shapeB]';
		}
	}
	
	/**
	 * Calculates the minimum amount of motion needed to separate the two colliders.
	 * This will Take their latest movement into account when determing which direction(s) to separate
	 * 
	 * @param   result  Optional point to use for the result
	 */
	static function computeShapeOverlapHelper
	(
		a:IFlxCollider, b:IFlxCollider
		, colliderA:FlxCollider, colliderB:FlxCollider
		, shapeA:FlxColliderShape, shapeB:FlxColliderShape
		, result:Null<FlxPoint>
	):FlxPoint
	{
		return switch [shapeA, shapeB]
		{
			case [CUSTOM(_, func), _]: func(b, result);
			case [_, CUSTOM(_, func)]: func(a, result).negate();
			case [AABB, AABB]: computeBoundsOverlap(colliderA, colliderB, result);
			case [shapeA, shapeB]: throw 'Unexpected types: [$shapeA, $shapeB]';
		}
	}
	
	//{ region    --- TILEMAP ---
	
	// /**
	//  * Helper to compute the overlap of two objects, this is used when
	//  * `objectA.computeOverlap(objectB)` is called on two objects
	//  */
	// public static function computeOverlapTilemap(tilemap:FlxBaseTilemap<FlxObject>, b:IFlxCollider, ?result:FlxPoint)
	// {
	// 	if (result == null)
	// 		result = FlxPoint.get();
	// 	else
	// 		result.set();
		
	// 	final overlap = FlxPoint.get();
	// 	function each (tile:FlxObject)
	// 	{
	// 		FlxColliderUtil.computeOverlap(tile, b, overlap);
	// 		// if (result.isZero() && (overlap.x != 0 || overlap.y != 0))
	// 		if (result.lengthSquared < overlap.lengthSquared)
	// 		{
	// 			result.copyFrom(overlap);
	// 			return true;
	// 		}
	// 		return false;
	// 	}
	// 	tilemap.forEachCollidingTile(b, each, false);
	// 	overlap.put();
	// 	return result;
	// }
	
	//{ endregion --- TILEMAP ---
	
	
	//{ region    --- AABB ---
	
	/**
	 * Helper to compute the overlap of two objects, this is used when
	 * `a.computeOverlap(b)` is called on two objects
	 * 
	 * @param   result  Optional point to use for the result
	 */
	overload public static inline extern function computeBoundsOverlap(a:FlxCollider, b:FlxCollider, ?result:FlxPoint)
	{
		return computeBoundsOverlapHelper(a, b, result);
	}
	
	/**
	 * Helper to compute the overlap of two objects, this is used when
	 * `a.computeOverlap(b)` is called on two objects
	 * 
	 * @param   result  Optional point to use for the result
	 */
	overload public static inline extern function computeBoundsOverlap(a:IFlxCollider, b:IFlxCollider, ?result:FlxPoint)
	{
		return computeBoundsOverlapHelper(a.getCollider(), b.getCollider(), result);
	}
	
	static function computeBoundsOverlapHelper(a:FlxCollider, b:FlxCollider, result:Null<FlxPoint>)
	{
		if (result == null)
			result = FlxPoint.get();
		
		if (a.overlapsBounds(b) == false)
			return result.set(0, 0);
		
		final allowCollisions = a.allowCollisions.and(b.allowCollisions.flip());
		if (allowCollisions == NONE)
			return result.set(0, 0);
		
		final moveDir = getCollisionEdges(a, b);
		// Do nothing IF the objects are NOT moving
		if (moveDir == NONE)
		{
			// Special case for when they are not moving, we still wanna separate
			if (lastOverlapped(a, b))
				return computeStillBoundsOverlapHelper(a, b, allowCollisions, result);
			
			return result.set(0, 0);
		}
		
		final dir = allowCollisions.and(moveDir);
		if (dir == NONE)
			return result.set(0, 0);
		
		// only X
		if (dir.hasAny(LEFT | RIGHT) && !dir.hasAny(UP | DOWN))
		{
			final overlap = computeBoundsOverlapX(a, b);
			
			return result.set(overlap, 0);
		}
		
		// only Y
		if (!dir.hasAny(LEFT | RIGHT) && dir.hasAny(UP | DOWN))
		{
			final overlap = computeBoundsOverlapY(a, b);
			
			return result.set(0, overlap);
		}
		
		result.set(computeBoundsOverlapX(a, b), computeBoundsOverlapY(a, b));
		
		final diff = FlxPoint.get();
		// Separate to the axis that has the least "deviation" from the original path
		final lengthX = diff.set(a.deltaX - result.x, a.deltaY).length + abs(result.x);
		final lengthY = diff.set(a.deltaX, a.deltaY - result.y).length + abs(result.y);
		diff.put();
		
		if (lengthX >= lengthY)
			result.x = 0;
		else
			result.y = 0;
		
		return result;
	}
	
	/**
	 * Computes the overlap to the nearest collidable edge. This assumes both colliders aren't
	 * moving, unlike `computeBoundsOverlap` which biases toward the direction of movement
	 * 
	 * @param   result  Optional point to use for the result
	 */
	static public function computeStillBoundsOverlap(a:FlxCollider, b:FlxCollider, ?result:FlxPoint)
	{
		if (result == null)
			result = FlxPoint.get();
		
		final allowed = a.allowCollisions.and(b.allowCollisions.flip());
		if (allowed.hasAny(ANY))
			return computeStillBoundsOverlapHelper(a, b, allowed, result);
		return result.set(0, 0);
	}
	
	static function computeStillBoundsOverlapHelper(a:FlxCollider, b:FlxCollider, allowed:FlxDirectionFlags, result:FlxPoint)
	{
		result.set(0, 0);
		
		if (allowed.has(LEFT | RIGHT))
		{
			final l = computeBoundsOverlapLeft(a, b);
			final r = computeBoundsOverlapRight(a, b);
			result.x = (abs(l) < abs(r) ? l : r);
		}
		else if (allowed.left)
			result.x = computeBoundsOverlapLeft(a, b);
		else if (allowed.right)
			result.x = computeBoundsOverlapRight(a, b);
		
		if (allowed.has(UP | DOWN))
		{
			final u = computeBoundsOverlapUp(a, b);
			final d = computeBoundsOverlapDown(a, b);
			result.y = (abs(u) < abs(d) ? u : d);
		}
		else if (allowed.up)
			result.y = computeBoundsOverlapUp(a, b);
		else if (allowed.down)
			result.y = computeBoundsOverlapDown(a, b);
		
		if (allowed.hasAny(LEFT | RIGHT) && allowed.hasAny(UP | DOWN))
		{
			if (abs(result.x) > abs(result.y))
				result.x = 0;
			else
				result.y = 0;
		}
		
		return result;
	}
	
	// public static function penetratedOnX(a:FlxCollider, b:FlxCollider)
	// {
	// 	return (lastOverlappedY(a, b) && a.bounds.overlapsY(b.bounds))
	// 		|| (checkForFullPenetrationX(a, b) && a.bounds.overlapsX(b.bounds) && lastOverlappedX(a, b));
	// }
	
	// public static function penetratedOnY(a:FlxCollider, b:FlxCollider)
	// {
	// 	return (lastOverlappedX(a, b) && a.bounds.overlapsX(b.bounds))
	// 		|| (checkForFullPenetrationY(a, b) && a.bounds.overlapsY(b.bounds) && lastOverlappedY(a, b));
	// }
	
	public static function lastOverlapped(a:FlxCollider, b:FlxCollider)
	{
		return lastOverlappedX(a, b) && lastOverlappedY(a, b);
	}
	
	public static function lastOverlappedX(a:FlxCollider, b:FlxCollider)
	{
		return a.last.x < b.last.x + b.width && a.last.x + a.width > b.last.x;
	}
	
	public static function lastOverlappedY(a:FlxCollider, b:FlxCollider)
	{
		return a.last.y < b.last.y + b.height && a.last.y + a.height > b.last.y;
	}
	
	// /**
	//  * Checks whether the colliders overlap, or if they did overlap this frame
	//  */
	// public static function checkForPenetration(a:FlxCollider, b:FlxCollider)
	// {
	// 	return a.bounds.overlaps(b.bounds)
	// 		|| (checkForFullPenetrationX(a, b) && (a.bounds.overlapsY(b.bounds) || lastOverlappedY(a, b)))
	// 		|| (checkForFullPenetrationY(a, b) && (a.bounds.overlapsX(b.bounds) || lastOverlappedX(a, b)));
	// }
	
	// /**
	//  * Checks whether one collider fully passed the other, this frame, in the X axis
	//  */
	// public static function checkForFullPenetrationX(a:FlxCollider, b:FlxCollider)
	// {
	// 	return (a.deltaX > b.deltaX
	// 		? a.left > b.right && a.last.x + a.width < b.last.x
	// 		: a.right < b.left && a.last.x > b.last.x + b.width);
	// }
	
	// /**
	//  * Checks whether one collider fully passed the other, this frame, in the Y axis
	//  */
	// public static function checkForFullPenetrationY(a:FlxCollider, b:FlxCollider)
	// {
	// 	return (a.deltaY > b.deltaY
	// 		? a.top > b.bottom && a.last.y + a.height < b.last.y
	// 		: a.bottom < b.top && a.last.y > b.last.y + b.height);
	// }
	
	inline public static function computeBoundsOverlapRight(a:FlxCollider, b:FlxCollider) return a.x + a.width - b.x;
	inline public static function computeBoundsOverlapLeft (a:FlxCollider, b:FlxCollider) return a.x - b.width - b.x;
	inline public static function computeBoundsOverlapDown (a:FlxCollider, b:FlxCollider) return a.y + a.height - b.y;
	inline public static function computeBoundsOverlapUp   (a:FlxCollider, b:FlxCollider) return a.y - b.height - b.y;
	
	/**
	 * Helper to compute the X overlap of two colliders' bounds. Usually called from
	 * computeOverlap() calls between certain collider types
	 */
	public static function computeBoundsOverlapX(a:FlxCollider, b:FlxCollider):Float
	{
		if (a.deltaX > b.deltaX)
			return computeBoundsOverlapRight(a, b);
		
		return computeBoundsOverlapLeft(a, b);
	}
	
	/**
	 * Helper to compute the Y overlap of two colliders' bounds. Usually called from
	 * computeOverlap() calls between certain collider types
	 */
	public static function computeBoundsOverlapY(a:FlxCollider, b:FlxCollider):Float
	{
		if (a.deltaY > b.deltaY)
			return computeBoundsOverlapDown(a, b);
		
		return computeBoundsOverlapUp(a, b);
	}
	
	//} endregion --- AABB ---
	
	/**
	 * Helper to determine which edges of `a`, if any, will strike the opposing edge of `b`
	 * based solely on their delta positions
	 * 
	 * @param   elseBoth  Whether to return `NONE` or "both" directions, when the objects are
	 *                    not moving relative to one another
	 */
	public static function getCollisionEdges(a:FlxCollider, b:FlxCollider, elseBoth = false)
	{
		return getCollisionEdgesX(a, b, elseBoth) | getCollisionEdgesY(a, b, elseBoth);
	}
	
	/**
	 * Helper to determine which horizontal edge of `a`, if any, will strike the opposing edge of `b`
	 * based solely on their delta positions
	 * 
	 * @param   elseBoth  Whether to return `NONE` or "both" directions, when the objects are
	 *                    not moving relative to one another
	 */
	public static function getCollisionEdgesX(a:FlxCollider, b:FlxCollider, elseBoth = false):FlxDirectionFlags
	{
		final deltaDiff = a.deltaX - b.deltaX;
		return abs(deltaDiff) < 0.0001 ? (elseBoth ? RIGHT | LEFT : NONE) : deltaDiff > 0 ? RIGHT : LEFT;
	}
	
	
	/**
	 * Helper to determine which vertical edge of `a`, if any, will strike the opposing edge of `b`
	 * based solely on their delta positions
	 * 
	 * @param   elseBoth  Whether to return `NONE` or "both" directions, when the objects are
	 *                    not moving relative to one another
	 */
	public static function getCollisionEdgesY(a:FlxCollider, b:FlxCollider, elseBoth = false):FlxDirectionFlags
	{
		final deltaDiff = a.deltaY - b.deltaY;
		return abs(deltaDiff) < 0.0001 ? (elseBoth ? DOWN | UP : NONE) : deltaDiff > 0 ? DOWN : UP;
	}
	
	// /**
	//  * Returns whether thetwo objects can collide in the X direction they are traveling.
	//  * Checks `allowCollisions`.
	//  * 
	//  * @param   elseBoth  Whether to return `NONE` or "both" directions, when the objects are
	//  *                    not moving relative to one another
	//  */
	// public static function checkCollisionEdgesX(a:FlxCollider, b:FlxCollider, elseBoth = false)
	// {
	// 	final dir = getCollisionEdgesX(a, b, elseBoth);
	// 	return (dir.has(RIGHT) && a.allowCollisions.right && b.allowCollisions.left)
	// 		|| (dir.has(LEFT ) && a.allowCollisions.left && b.allowCollisions.right);
	// }
	
	// /**
	//  * Returns whether thetwo objects can collide in the Y direction they are traveling.
	//  * Checks `allowCollisions`.
	//  * 
	//  * @param   elseBoth  Whether to return `NONE` or "both" directions, when the objects are
	//  *                    not moving relative to one another
	//  */
	// public static function checkCollisionEdgesY(a:FlxCollider, b:FlxCollider, elseBoth = false)
	// {
	// 	final dir = getCollisionEdgesY(a, b, elseBoth);
	// 	return (dir.has(DOWN) && a.allowCollisions.down && b.allowCollisions.up)
	// 		|| (dir.has(UP  ) && a.allowCollisions.up && b.allowCollisions.down);
	// }
}

/**
 * Interface for object with colliders
 * 
 * @since 6.3.0
 */
interface IFlxCollider
{
	/**
	 * The collider of this object
	 * **Note:** For FlxObjects calling this will copy the objects collision properties into the collider
	 */
	function getCollider():FlxCollider;
}

/**
 * Determines when to apply collision drag to one object that collided with another.
 * 
 * @since 6.3.0
 */
enum abstract FlxCollisionDragType(Int)
{
	/** Never drags on colliding objects. */
	var NEVER = 0;

	/** Always drags on colliding objects. */
	var ALWAYS = 1;

	/** Drags when colliding with immovable objects. */
	var IMMOVABLE = 2;

	/** Drags when colliding with heavier objects. Immovable objects have infinite mass. */
	var HEAVIER = 3;
}

/**
 * Various ways to constrain or apply forces to a moving object
 * 
 * @since 6.3.0
 */
enum FlxForceType
{
	/** Applies no force */
	NONE;
	
	/** Applies two separate forces on the x and y axis */
	ORTHO(x:Float, y:Float);
	
	/** Applies a force along the direction of movement */
	LINEAR(amount:Float);
}

/**
 * Various ways to apply drag to a collider
 * 
 * @since 6.3.0
 */
enum FlxDragMode
{
	/** Drag is applied every frame */
	ALWAYS;
	
	/** Drag is applied every frame that the object is not accelerating */
	INERTIAL;
	
	/** Drag is applied every frame that the object is not accelerating in the current direction of motion */
	SKID;
}

private inline function abs(n:Float)
{
	return n > 0 ? n : -n;
}

private inline function min(a:Float, b:Float)
{
	return a < b ? a : b;
}

private inline function max(a:Float, b:Float)
{
	return a > b ? a : b;
}